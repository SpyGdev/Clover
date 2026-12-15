#import "Host.h"
#import "Shared/ShaderPort/SGPortCards.h"
#import "Shared/ShaderPort/SGPortNativeCard.h"
#import "Shared/ShaderPort/SGPortCue.h"
#import <stdatomic.h>
#import <MediaPlayer/MediaPlayer.h>

static void (*setExtras)(NSString *, NSDictionary *, NSString *);
static void (*posterFor)(NSURL *, void (^)(UIImage *));
// Newer hosts export the cancellable layout writer. A nil text layer and
// style 0 keep our completed card as a single held frame.
static BOOL (*writeLayout)(NSURL *, CGImageRef, CGImageRef, NSString *, NSString *, NSString *, NSString *,
                           CGSize, NSInteger, NSInteger, BOOL (^)(void));
static BOOL (*writeStill)(NSURL *, CGImageRef, NSString *, NSString *, CGSize, NSInteger);
static BOOL (*writeBackdrop)(NSURL *, CGImageRef, CGSize, int32_t, BOOL (^)(void));
static NSString *const owner = @"shaders.companion";
static NSString *const artistOwner = @"shaders.artist";
static NSString *heldArtist, *heldTitle;
static NSString *const savedArtwork = @"spotifyglass.shaderport.savedNativeArtwork";
static SGPortShader *selected;
static NSString *trackURI, *published;
static NSData *desiredCard;
static SGPortNativeCard *nativeCards;
static NSString *cardNamespace;
// Request callbacks run outside the main queue. A new line or track retires the old request.
static atomic_uint_fast64_t artworkRevision;
static NSArray *titleLines;
static UIImage *fallbackCover;
static BOOL hadArtworkSupport, waitingForMovie, triedMovie, readingPoster;
static NSUInteger generation;
static NSUInteger artworkChecks;
static dispatch_source_t cue;
static dispatch_queue_t writer;

static void update(void) API_AVAILABLE(ios(26.0));

static void stopCue(void) {
    if (cue) dispatch_source_cancel(cue);
    cue = nil;
}

static void wakeAfter(NSTimeInterval seconds) API_AVAILABLE(ios(26.0)) {
    if (!cue) {
        cue = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
        dispatch_source_set_event_handler(cue, ^{ update(); });
        dispatch_activate(cue);
    }
    dispatch_source_set_timer(cue, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC)),
                              DISPATCH_TIME_FOREVER, NSEC_PER_MSEC * 25);
}

static void clearOffer(void) {
    atomic_fetch_add(&artworkRevision, 1);
    if (published) setExtras(owner, nil, nil);
    published = nil;
    if (heldArtist) {
        setExtras(artistOwner, nil, nil);
        // Retrine removes stale extras by key. Put back the original metadata
        // if that also removed the artist, letting its lyric hook take over.
        MPNowPlayingInfoCenter *center = MPNowPlayingInfoCenter.defaultCenter;
        NSDictionary *info = center.nowPlayingInfo;
        if ([heldTitle isEqual:info[MPMediaItemPropertyTitle]] && !info[MPMediaItemPropertyArtist] &&
            [trackURI isEqual:SGURIString(SGPlayerState().track.URI)]) {
            NSMutableDictionary *restored = info.mutableCopy;
            restored[MPMediaItemPropertyArtist] = heldArtist;
            center.nowPlayingInfo = restored;
        }
        heldArtist = heldTitle = nil;
    }
}

// Leave the host artwork in place until Clover has an offer.
static BOOL takeArtwork(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSInteger choice = [defaults integerForKey:SGKeyLockScreenArtwork];
    if (![defaults objectForKey:savedArtwork]) {
        NSNumber *prior = [defaults objectForKey:SGKeyLockScreenArtwork];
        [defaults setInteger:prior ? choice : -1 forKey:savedArtwork];
    }
    if (choice == SGLockArtworkOff) return NO;
    [defaults setInteger:SGLockArtworkOff forKey:SGKeyLockScreenArtwork];
    SGPrefsChanged();
    return YES;
}

static void restoreArtwork(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSNumber *prior = [defaults objectForKey:savedArtwork];
    if (!prior) return;
    [defaults removeObjectForKey:savedArtwork];
    if ([defaults integerForKey:SGKeyLockScreenArtwork] == SGLockArtworkOff) {
        if (prior.integerValue < 0) [defaults removeObjectForKey:SGKeyLockScreenArtwork];
        else [defaults setInteger:prior.integerValue forKey:SGKeyLockScreenArtwork];
    }
    SGPrefsChanged();
}

static BOOL nativeChoiceChanged(void) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    return [defaults objectForKey:savedArtwork] && [defaults integerForKey:SGKeyLockScreenArtwork] != SGLockArtworkOff;
}

static void yieldArtwork(void) API_AVAILABLE(ios(26.0)) {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:savedArtwork];
    SGShaderPortSetPick(SGShaderPortSpotLockScreen, nil);
    update();
}

static UIImage *previewImage(UIImage *image, CGSize size) {
    if (size.width < 1 || size.height < 1 || size.width > 2048 || size.height > 2048 ||
        CGSizeEqualToSize(image.size, size)) return image;
    CGFloat scale = MAX(size.width / image.size.width, size.height / image.size.height);
    CGSize filled = CGSizeMake(image.size.width * scale, image.size.height * scale);
    CGRect rect = CGRectMake((size.width - filled.width) * .5, (size.height - filled.height) * .5, filled.width, filled.height);
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) { [image drawInRect:rect]; }];
}

// A Metal movie or a previously captured web layout already has a poster.
static SGPortCardImageRequest readyImage(UIImage *image) {
    return ^(BOOL (^current)(void), void (^reply)(UIImage *)) {
        reply(current() ? image : nil);
    };
}

static void offer(NSURL *file, SGPortCardImageRequest request, NSString *identifier, NSUInteger round) API_AVAILABLE(ios(26.0)) {
    if (SGCloverPaused() || !file || !request || round != generation || selected != SGShaderPortLockPick() ||
        [published isEqualToString:identifier] || ![trackURI isEqual:SGURIString(SGPlayerState().track.URI)]) return;
    NSString *title = SGPlayerState().track.trackTitle;
    if (!title.length) return;
    if (nativeChoiceChanged()) { yieldArtwork(); return; }
    if (takeArtwork()) {
        // Let observers retire native offers before adding ours.
        uint64_t revision = atomic_load(&artworkRevision);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (revision == atomic_load(&artworkRevision)) offer(file, request, identifier, round);
        });
        return;
    }
    BOOL card = selected.lockStyle != nil;
    uint64_t revision = atomic_fetch_add(&artworkRevision, 1) + 1;
    BOOL (^current)(void) = ^BOOL{
        return revision == atomic_load(&artworkRevision) && !SGCloverPaused();
    };
    MPMediaItemAnimatedArtwork *art = [[MPMediaItemAnimatedArtwork alloc] initWithArtworkID:identifier
        previewImageRequestHandler:^(CGSize size, void (^done)(UIImage *)) {
            if (!current()) { done(nil); return; }
            request(current, ^(UIImage *image) {
                UIImage *preview = image && current() ? previewImage(image, size) : nil;
                done(current() ? preview : nil);
            });
        } videoAssetFileURLRequestHandler:^(CGSize size, void (^done)(NSURL *)) {
            if (!current()) { done(nil); return; }
            if (!card) { done(file); return; }
            // Make a file only if MediaPlayer requests video. Serialize writes
            // and recheck the cache for simultaneous requests for this cue.
            request(current, ^(UIImage *image) {
                if (!image.CGImage || !current()) { done(nil); return; }
                dispatch_async(writer, ^{
                    if (!current()) { done(nil); return; }
                    BOOL ready = [NSFileManager.defaultManager fileExistsAtPath:file.path];
                    if (!ready) {
                        CGSize canvas = CGSizeMake(480, 640);
                        if (writeLayout)
                            ready = writeLayout(file, image.CGImage, NULL, nil, nil, nil, nil, canvas, 0, 0, current);
                        else if (writeBackdrop)
                            ready = writeBackdrop(file, image.CGImage, canvas, 15, current);
                        else
                            ready = writeStill(file, image.CGImage, nil, nil, canvas, 0);
                    }
                    if (!ready && current()) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (!current()) return;
                            selected.clipStatus = @"Card encoding failed";
                            SGLog(@"shader port: card encoding failed for %@", selected.name);
                        });
                    }
                    done(ready && current() ? file : nil);
                });
            });
        }];
    // The artist-row hook is installed at launch. Toggling its preference
    // cannot stop it live; use Retrine's title-scoped metadata compositor.
    NSString *artist = SGPlayerState().track.artistName;
    if (!heldArtist && artist.length && SGFlag(@"spotifyglass.lockScreenLyrics", NO)) {
        heldArtist = artist;
        heldTitle = title;
        setExtras(artistOwner, @{MPMediaItemPropertyArtist:artist}, title);
    }
    setExtras(owner, @{MPNowPlayingInfoProperty3x4AnimatedArtwork: art}, title);
    published = identifier;
    selected.clipStatus = selected.lockStyle ? @"Card ready" : @"Clip ready";
}

static void resetTrack(SGPortShader *pick, NSString *uri) {
    generation++;
    stopCue();
    clearOffer();
    restoreArtwork();
    SGShaderPortCancelLockClip();
    SGPortCardsReset();
    selected.clipStatus = nil;
    selected = pick;
    trackURI = uri;
    desiredCard = nil;
    nativeCards = nil;
    cardNamespace = nil;
    artworkChecks = 0;
    titleLines = nil;
    fallbackCover = nil;
    hadArtworkSupport = triedMovie = waitingForMovie = readingPoster = NO;
}

static void updateMovie(void) API_AVAILABLE(ios(26.0)) {
    if (published || waitingForMovie || triedMovie) return;
    triedMovie = waitingForMovie = YES;
    NSUInteger round = generation;
    SGShaderPortLockClip(selected, trackURI, ^(NSURL *file) {
        if (round != generation) return;
        if (!file) {
            waitingForMovie = NO;
            restoreArtwork();
            return;
        }
        readingPoster = YES;
        selected.clipStatus = @"Preparing preview…";
        posterFor(file, ^(UIImage *image) {
            if (round != generation) return;
            readingPoster = waitingForMovie = NO;
            if (!image) {
                selected.clipStatus = @"Preview failed";
                restoreArtwork();
                return;
            }
            offer(file, readyImage(image), [@"shaders-" stringByAppendingString:file.lastPathComponent], round);
        });
    });
}

static UIImage *coverFor(SPTPlayerTrack *track) {
    UIImage *cover = SGRShaderArtworkForURI(trackURI);
    if (cover) return cover;
    if (fallbackCover) return fallbackCover;
    NSDictionary *info = MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo;
    MPMediaItemArtwork *art = info[MPMediaItemPropertyArtwork];
    if ([track.trackTitle isEqual:info[MPMediaItemPropertyTitle]] &&
        [track.artistName isEqual:info[MPMediaItemPropertyArtist]] && [art isKindOfClass:MPMediaItemArtwork.class])
        fallbackCover = [art imageWithSize:CGSizeMake(480, 480)];
    return fallbackCover;
}

// Snapshot only the text used by this cue. MediaPlayer may ask for a
// preview, a video, both or neither. Do not draw until it actually asks.
static void offerNativeCard(SPTPlayerTrack *track, SGKaraokeLine *line, SGKaraokeLine *next) API_AVAILABLE(ios(26.0)) {
    UIImage *cover = coverFor(track);
    if (!nativeCards || nativeCards.cover != cover) {
        nativeCards = [[SGPortNativeCard alloc] initWithStyle:selected.lockStyle cover:cover];
        cardNamespace = NSUUID.UUID.UUIDString;
    }
    NSString *words = line ? SGKaraokeLineText(line) : nil;
    NSString *translation = line.translation;
    NSString *following = next ? SGKaraokeLineText(next) : nil;
    if (!words.length && !following.length) {
        words = track.trackTitle;
        translation = track.artistName;
    }
    // Repeated choruses and seeks within the same track can share a file.
    // Include the text so translations arriving later refresh the artwork.
    NSData *key = [NSJSONSerialization dataWithJSONObject:@[cardNamespace, words ?: @"", translation ?: @"", following ?: @""]
                                                   options:0 error:nil];
    if (!key) return;
    NSString *identifier = [@"clover-native-" stringByAppendingString:SGPortCardDigest(key)];
    if ([published isEqual:identifier]) return;
    SGPortCardImageRequest request = [nativeCards requestForIdentifier:identifier line:words
                                                          translation:translation next:following];
    offer(SGMotionMadeFile(identifier), request, identifier, generation);
}

static void updateCard(SPTPlayerState *state) API_AVAILABLE(ios(26.0)) {
    if (!writeLayout && !writeStill && !writeBackdrop) {
        selected.clipStatus = @"Card encoder unavailable on this host";
        return;
    }
    BOOL web = SGPortUsesWebLayout(selected);
    BOOL playing = state.isPlaying && !state.isPaused;
    BOOL foreground = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    // Only exact HTML layouts depend on foreground snapshots.
    if (web && !foreground && !SGPortHasCachedCards()) {
        stopCue();
        selected.clipStatus = @"Waiting for foreground";
        return;
    }
    NSString *track = SGKaraokePlayingTrack();
    NSArray<SGKaraokeLine *> *lines = track ? SGKaraokeLinesForTrack(track) : nil;
    if (track && !lines && (foreground || (!web && playing)) && !SGKaraokeLooking(track))
        SGKaraokeRequestLyrics(track);
    BOOL titleOnly = !lines.count || SGKaraokeLinesTiming(lines) == SGKaraokeTimingNone;
    if (titleOnly && !web) {
        stopCue();
        offerNativeCard(state.track, nil, nil);
        return;
    }
    if (titleOnly) {
        if (!titleLines) {
            SGKaraokeWord *word = [NSClassFromString(@"SGKaraokeWord") new];
            SGKaraokeLine *line = [NSClassFromString(@"SGKaraokeLine") new];
            if (!word || !line) return;
            word.text = state.track.trackTitle ?: @"";
            line.words = @[word];
            titleLines = @[line];
        }
        lines = titleLines;
    }
    NSInteger position = SGKaraokePositionMs() - SGKaraokeDelayMs();
    NSInteger index = titleOnly ? 0 : SGKaraokeLeadLine(lines, position);
    SGKaraokeLine *line = index >= 0 ? lines[index] : nil;
    SGKaraokeLine *next = index + 1 < (NSInteger)lines.count ? lines[index + 1] : nil;
    SGPortCue timing = titleOnly ? (SGPortCue){false, -1}
        : SGPortCueAt(position, line != nil, line ? SGKaraokeSungEnd(line) : 0, next != nil, next.start, SGKaraokeBreakMs);
    if (timing.delayMs > 0 && playing)
        wakeAfter(MAX(.05, (timing.delayMs + 5.) / (1000. * MAX(.5, state.playbackSpeed))));
    else stopCue();
    if (!web) {
        offerNativeCard(state.track, timing.resting ? nil : line, next);
        return;
    }
    NSData *jpeg = SGPortCardFor(selected, lines, coverFor(state.track), index, timing.resting, ^{ update(); });
    if (!jpeg || (published && desiredCard == jpeg)) return;
    desiredCard = jpeg;
    NSString *identifier = [@"shaders-still-v1-" stringByAppendingString:SGPortCardDigest(jpeg)];
    if ([published isEqual:identifier]) return;
    UIImage *image = [UIImage imageWithData:jpeg];
    if (image.CGImage) offer(SGMotionMadeFile(identifier), readyImage(image), identifier, generation);
}

static void update(void) {
    SGPortShader *pick = SGShaderPortLockPick();
    SPTPlayerState *state = SGPlayerState();
    NSString *uri = SGURIString(state.track.URI);
    if (!pick || SGCloverPaused() || !uri.length || !state.track.trackTitle.length) {
        if (selected) resetTrack(nil, nil);
        restoreArtwork();
        return;
    }
    if (nativeChoiceChanged()) { yieldArtwork(); return; }
    if (pick != selected || ![uri isEqual:trackURI]) resetTrack(pick, uri);
    if (![MPNowPlayingInfoCenter.supportedAnimatedArtworkKeys containsObject:MPNowPlayingInfoProperty3x4AnimatedArtwork]) {
        if (hadArtworkSupport) resetTrack(pick, uri);
        pick.clipStatus = @"Waiting for 3:4 artwork support";
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive && artworkChecks++ < 6) wakeAfter(1);
        else stopCue();
        return;
    }
    hadArtworkSupport = YES;
    if (pick.lockStyle) updateCard(state);
    else {
        stopCue();
        if (!state.isPlaying || state.isPaused) {
            if (waitingForMovie && !readingPoster) {
                SGShaderPortCancelLockClip();
                waitingForMovie = triedMovie = NO;
            }
            if (!published && !waitingForMovie) pick.clipStatus = @"Waiting for playback";
            return;
        }
        updateMovie();
    }
}

API_AVAILABLE(ios(26.0))
@interface ShaderHostLockObserver : NSObject <SGPlayerStateObserver>
@end
@implementation ShaderHostLockObserver {
    NSString *_track;
    NSTimeInterval _position, _reported;
}
- (void)playerStateDidReport:(SPTPlayerState *)state {
    if (!selected.lockStyle) return;
    NSString *uri = SGURIString(state.track.URI);
    NSTimeInterval now = CACurrentMediaTime();
    NSTimeInterval position = state.position;
    BOOL seek = [uri isEqual:_track] && fabs(position - _position) > (now - _reported) * MAX(1, state.playbackSpeed) + .5;
    _track = uri;
    _position = position;
    _reported = now;
    if (seek) update();
}
- (void)playerStateDidChange:(SPTPlayerState *)state {
    if (selected || SGShaderPortOn()) {
        ShaderHostRefreshFeed();
        update();
    }
}
@end

void ShaderHostInstallLockScreen(void) {
    if (@available(iOS 26.0, *)) {
        void (*observe)(id<SGPlayerStateObserver>) = ShaderHostSymbol("SGAddPlayerStateObserver");
        setExtras = ShaderHostSymbol("SGNowPlayingSetExtras");
        posterFor = ShaderHostSymbol("SGMotionPoster");
        if (!observe || !setExtras || !posterFor) return;
        writeLayout = ShaderHostSymbol("SGLyricsClipWriteWithLayout");
        writeStill = ShaderHostSymbol("SGLyricsClipWrite");
        writeBackdrop = ShaderHostSymbol("SGLyricsClipWriteBackdrop");
        writer = dispatch_queue_create("shaders.companion.cards",
            dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
        static ShaderHostLockObserver *observer;
        observer = [ShaderHostLockObserver new];
        observe(observer);
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (!waitingForMovie || readingPoster) return;
            SGShaderPortCancelLockClip();
            waitingForMovie = NO;
            selected.clipStatus = @"Waiting for foreground";
            restoreArtwork();
        }];
        for (NSString *name in @[SGShaderPortDidChangeNotification, SGShaderPortPaletteReadyNotification,
                                 @"spotifyglass.karaoke.linesKept", UIApplicationDidBecomeActiveNotification,
                                 NSProcessInfoPowerStateDidChangeNotification, NSProcessInfoThermalStateDidChangeNotification]) {
            [center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if ([name isEqual:SGShaderPortDidChangeNotification] && selected &&
                        [note.object isEqual:@(SGShaderPortSpotLockScreen)]) resetTrack(nil, nil);
                    if ([name isEqual:UIApplicationDidBecomeActiveNotification] ||
                        ([name isEqual:SGShaderPortDidChangeNotification] &&
                         [note.object isEqual:@(SGShaderPortSpotLockScreen)])) {
                        artworkChecks = 0;
                        if (!waitingForMovie) triedMovie = NO;
                    }
                    if ([name isEqual:SGShaderPortPaletteReadyNotification] || [name isEqual:UIApplicationDidBecomeActiveNotification] ||
                        [name isEqual:NSProcessInfoPowerStateDidChangeNotification] ||
                        [name isEqual:NSProcessInfoThermalStateDidChangeNotification]) triedMovie = NO;
                    update();
                });
            }];
        }
        [center addObserverForName:NSUserDefaultsDidChangeNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (!nativeChoiceChanged()) return;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (nativeChoiceChanged()) yieldArtwork();
            });
        }];
        [center addObserverForName:@"spotifyglass.nowPlayingInfoDidChange" object:nil queue:nil usingBlock:^(NSNotification *note) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!published && !waitingForMovie && SGShaderPortLockPick()) update();
            });
        }];
        update();
    }
}
