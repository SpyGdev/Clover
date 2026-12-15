#import "Host.h"
#import "Shared/ShaderPort/SGPortCards.h"
#import <CommonCrypto/CommonDigest.h>
#import <MediaPlayer/MediaPlayer.h>

static void (*setExtras)(NSString *, NSDictionary *, NSString *);
static void (*posterFor)(NSURL *, void (^)(UIImage *));
static NSInteger (*msToChange)(NSArray *, NSInteger, NSInteger);
static BOOL (*writeStill)(NSURL *, CGImageRef, NSString *, NSString *, CGSize, NSInteger);
static BOOL (*writeBackdrop)(NSURL *, CGImageRef, CGSize, int32_t, BOOL (^)(void));
static NSString *const owner = @"shaders.companion";
static NSString *const artistOwner = @"shaders.artist";
static NSString *heldArtist, *heldTitle;
static NSString *const savedArtwork = @"spotifyglass.shaderport.savedNativeArtwork";
static SGPortShader *selected;
static NSString *trackURI, *published, *pendingCard;
static NSData *desiredCard;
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

static void offer(NSURL *file, UIImage *image, NSString *identifier, NSUInteger round) API_AVAILABLE(ios(26.0)) {
    if (SGCloverPaused() || !file || !image || round != generation || selected != SGShaderPortLockPick() ||
        [published isEqualToString:identifier] || ![trackURI isEqual:SGURIString(SGPlayerState().track.URI)]) return;
    NSString *title = SGPlayerState().track.trackTitle;
    if (!title.length) return;
    if (nativeChoiceChanged()) { yieldArtwork(); return; }
    if (takeArtwork()) {
        // Let observers retire native offers before adding ours.
        dispatch_async(dispatch_get_main_queue(), ^{ offer(file, image, identifier, round); });
        return;
    }
    MPMediaItemAnimatedArtwork *art = [[MPMediaItemAnimatedArtwork alloc] initWithArtworkID:identifier
        previewImageRequestHandler:^(CGSize size, void (^done)(UIImage *)) {
            done(previewImage(image, size));
        } videoAssetFileURLRequestHandler:^(CGSize size, void (^done)(NSURL *)) {
            done(file);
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
    pendingCard = nil;
    desiredCard = nil;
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
            offer(file, image, [@"shaders-" stringByAppendingString:file.lastPathComponent], round);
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

static void updateCard(SPTPlayerState *state) API_AVAILABLE(ios(26.0)) {
    if (!writeStill && !writeBackdrop) {
        selected.clipStatus = @"Card encoder unavailable on this host";
        return;
    }
    NSString *track = SGKaraokePlayingTrack();
    NSArray<SGKaraokeLine *> *lines = track ? SGKaraokeLinesForTrack(track) : nil;
    if (track && !lines && !SGKaraokeLooking(track)) SGKaraokeRequestLyrics(track);
    BOOL titleOnly = !lines.count || SGKaraokeLinesTiming(lines) == SGKaraokeTimingNone;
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
    BOOL far = index + 1 >= (NSInteger)lines.count || lines[index + 1].start - position > SGKaraokeBreakMs;
    BOOL resting = !titleOnly && (index < 0 || (far && position > SGKaraokeSungEnd(lines[index]) + SGKaraokeBreakMs));
    if (!titleOnly && msToChange && state.isPlaying && !state.isPaused) {
        NSInteger next = msToChange(lines, position, -1);
        if (next > 0) wakeAfter(MAX(.05, (next + 5) / (1000. * MAX(.5, state.playbackSpeed))));
        else stopCue();
    } else stopCue();
    NSData *jpeg = SGPortCardFor(selected, lines, coverFor(state.track), index, resting, ^{ update(); });
    desiredCard = jpeg;
    if (!jpeg) return;
    uint8_t digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(jpeg.bytes, (CC_LONG)jpeg.length, digest);
    NSMutableString *identifier = [NSMutableString stringWithString:@"shaders-card-"];
    for (NSUInteger i = 0; i < sizeof(digest); i++) [identifier appendFormat:@"%02x", digest[i]];
    if ([published isEqual:identifier] || pendingCard) return;
    pendingCard = identifier;
    NSUInteger round = generation;
    dispatch_async(writer, ^{
        UIImage *image = [UIImage imageWithData:jpeg];
        NSURL *file = SGMotionMadeFile(identifier);
        BOOL ready = file && [NSFileManager.defaultManager fileExistsAtPath:file.path];
        if (!ready && image.CGImage && file) {
            CGSize size = CGSizeMake(480, 640);
            ready = writeBackdrop ? writeBackdrop(file, image.CGImage, size, 15, nil) :
                writeStill(file, image.CGImage, nil, nil, size, 0);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (round != generation) return;
            pendingCard = nil;
            if (![desiredCard isEqual:jpeg]) { update(); return; }
            if (ready) offer(file, image, identifier, round);
            else {
                selected.clipStatus = @"Card encoding failed";
                restoreArtwork();
            }
        });
    });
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
        msToChange = ShaderHostSymbol("SGKaraokeMsToChange");
        writeStill = ShaderHostSymbol("SGLyricsClipWrite");
        writeBackdrop = ShaderHostSymbol("SGLyricsClipWriteBackdrop");
        writer = dispatch_queue_create("shaders.companion.cards", DISPATCH_QUEUE_SERIAL);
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
