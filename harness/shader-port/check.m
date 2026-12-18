// Exercise the actual parser, line atlas builder and Metal pipelines on Apple silicon.
#import "Shared/ShaderPort/SGShaderPortStore.m"
#import "Shared/ShaderPort/SGPortLine.m"
#import "Shared/ShaderPort/SGPortRenderer.m"
#ifdef CLOVER_CHECK_HOST_SPECTRUM
#import "Redesigned/Player/SGRSpectrum.h"

static void checkSpectrum(void) {
    float samples[4096], bins[128], wave[256], keys[12];
    for (int i=0; i<4096; i++) samples[i] = .7*sin(2*M_PI*440*i/48000.);
    SGRSpectrumPrepare();
    SGRSpectrumShaderEnabled(1);
    SGRSpectrumFeed(samples,4096,48000);
    SGRSpectrumShaderRead(bins,wave,keys);
    assert(!memcmp(wave,samples+3840,sizeof(wave)));
    assert(keys[9] > .5 && keys[9] > keys[3]);
    int peak = 0;
    for (int i=1; i<128; i++) if (bins[i]>bins[peak]) peak = i;
    assert(peak >= 47 && peak <= 51 && bins[peak] > .5);
    SGRSpectrumShaderEnabled(0);
}
#endif

static SGPortLine *fixture(id<MTLDevice> device, NSDictionary *manifest) {
    SGPortWord *a = [SGPortWord new], *b = [SGPortWord new];
    a.text = @"Say"; a.bounds = CGRectMake(0,0,50,32); a.end = .7;
    b.text = @"hello"; b.bounds = CGRectMake(56,0,60,32); b.start = .7; b.end = 2;
    SGPortLine *line = [[SGPortLine alloc] initWithDevice:device words:@[a,b] size:CGSizeMake(122,32) em:24 scale:1 manifest:manifest];
    SGPortLineRecord record = line.record;
    record.rect = (simd_float4){17,78,122,32};
    record.index = 1; record.singing = 1; record.end = record.sungEnd = 2;
    line.record = record;
    assert(line && line.words.pixelFormat == MTLPixelFormatR8Uint && line.data.height == 4);
    uint8_t ids[2];
    for (int i=0; i<2; i++)
        [line.words getBytes:ids+i bytesPerRow:1 fromRegion:MTLRegionMake2D(25+60*i-record.texRect.x,16-record.texRect.y,1,1) mipmapLevel:0];
    assert(ids[0] == 0 && ids[1] == 1);
    return line;
}

// Motion Edit reconstructs the glyph pivot with row.top + row.baseline.
// Check the actual GPU table and rendered rows for a two-line timed lyric.
static SGPortLine *checkWrappedLyrics(SGPortRenderer *r, NSDictionary *manifest) {
    SGPortWord *a = [SGPortWord new], *b = [SGPortWord new];
    a.text = b.text = @"Clover";
    a.bounds = CGRectMake(0, 0, 84, 32);
    b.bounds = CGRectMake(32, 38, 84, 32);
    a.end = b.start = 1;
    b.end = 2;
    SGPortLine *line = [[SGPortLine alloc] initWithDevice:r.device words:@[a,b] size:CGSizeMake(122,70)
                                                    em:24 scale:2 manifest:manifest];
    assert(line && line.record.rowCount == 2);
    simd_float4 rows[2], spans[2];
    [line.data getBytes:rows bytesPerRow:sizeof(rows) fromRegion:MTLRegionMake2D(0,2,2,1) mipmapLevel:0];
    [line.data getBytes:spans bytesPerRow:sizeof(spans) fromRegion:MTLRegionMake2D(0,3,2,1) mipmapLevel:0];
    for (int i = 0; i < 2; i++) {
        assert(rows[i].z > 0 && rows[i].z <= rows[i].y);
        assert(fabsf(rows[i].x + rows[i].z - (i * 38 + rows[0].z)) < .01f);
        if ([manifest[@"layout"][@"align"] isEqual:@"center"])
            assert(fabsf((spans[i].x + spans[i].y) * .5f - 61) < .01f);
        uint8_t pixels[64][244][4];
        int x = roundf(-line.record.texRect.x * 2), y = roundf((rows[i].x - line.record.texRect.y) * 2);
        [line.glyphs getBytes:pixels bytesPerRow:sizeof(pixels[0]) fromRegion:MTLRegionMake2D(x,y,244,64) mipmapLevel:0];
        int ink = 0;
        for (int j=0; j<64; j++) for (int k=0; k<244; k++) ink += pixels[j][k][0] > 128;
        assert(ink > 100);
    }
    return line;
}

static NSData *render(SGPortRenderer *r, float time, BOOL lines) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:160 height:224 mipmapped:NO];
    d.storageMode = MTLStorageModeShared;
    d.usage = MTLTextureUsageRenderTarget;
    id<MTLTexture> tex = [r.device newTextureWithDescriptor:d];
    SGPortFrame f = {.size={160,224},.scale=1,.time=time,.sinceTrackChange=time,.delta=1.f/60,.index=(uint32_t)(time*60),
        .position=time,.duration=120,.rate=1,.playing=YES,.lineCount=3,.focusLine=1,.em=24,.anchor=78,.margin=17,
        .bass=.5*time,.mid=.3*time,.treble=.6,.beat=.7*time,.beatCount=floor(time*2),.bpm=110,
        .motion=time,.trackSeed=.34,.tiltX=.3*time,.tiltY=-.1*time};
    [r.lines.firstObject updateAt:time];
    NSArray *saved = r.lines;
    if (!lines) r.lines = nil;
    id<MTLCommandBuffer> cmd = [r draw:f into:tex opaque:NO];
    r.lines = saved;
    [cmd commit]; [cmd waitUntilCompleted];
    if (cmd.status != MTLCommandBufferStatusCompleted) { NSLog(@"GPU error %@",cmd.error); return nil; }
    NSMutableData *data = [NSMutableData dataWithLength:160*d.height*4];
    [tex getBytes:data.mutableBytes bytesPerRow:160*4 fromRegion:MTLRegionMake2D(0,0,160,d.height) mipmapLevel:0];
    return data;
}

// A changing frame alone cannot prove parameter packing, texture rows or feedback.
static void checkBindings(void) {
    SGPortShader *s = [SGPortShader new];
    s.source = @"#include <metal_stdlib>\nusing namespace metal;\n"
        "struct Bank { float4 inner[4]; }; struct Frame { Bank paramSlots; };"
        "vertex float4 chromaVertex(uint i [[vertex_id]]) {return float4(float2((i<<1)&2u,i&2u)*2-1,0,1);}"
        "fragment float4 other() {return float4(0);}"
        "fragment float4 chromaFragment(constant Frame& f [[buffer(0)]],"
        "texture2d<float> chromaPreviousTexture [[texture(4)]],texture2d<float> chromaSoundTexture [[texture(3)]]) {"
        "float4 p=f.paramSlots.inner[3];"
        "float last=chromaPreviousTexture.read(uint2(0)).r;"
        "return float4(last+p.x,p.y+chromaSoundTexture.read(uint2(127,0)).x,"
        "p.z+p.w+chromaSoundTexture.read(uint2(255,1)).x,1);}";
    s.params = paramsFromArray(@[@{@"id":@"tint",@"type":@"color",@"default":@"#204010",@"slot":@12},
                                 @{@"id":@"gain",@"default":@.25,@"slot":@15}]);
    SGPortRenderer *r = [[SGPortRenderer alloc] initWithShader:s];
    assert(!r.problem && r.feedback);
    float spectrum[128] = {}, wave[256] = {};
    spectrum[127] = .25;
    wave[255] = -.125;
    [r takeSound:spectrum wave:wave];
    NSData *first = render(r,0,NO), *second = render(r,0,NO);
    const uint8_t *a = first.bytes, *b = second.bytes;
    assert(a && b && a[0]==48 && a[1]==128 && a[2]==32 && b[2]==64);
    SGShaderPortFeed *feed = [SGShaderPortFeed new];
    feed.trackURI = @"another";
    [r takeFeed:feed];
    assert([first isEqual:render(r,0,NO)]);
}

int main(int argc, char **argv) { @autoreleasepool {
    if (argc != 2) return 2;
#ifdef CLOVER_CHECK_HOST_SPECTRUM
    checkSpectrum();
#endif
    checkBindings();
    NSMutableDictionary *library = [NSMutableDictionary dictionary];
    collect([NSURL fileURLWithPath:@(argv[1])], YES, library);
    NSUInteger player=0, lyrics=0, failed=0, changed=0, feedback=0, backgrounds=0, maps=0, atlases=0, missing=0;
    SGShaderPortFeed *feed = [SGShaderPortFeed new];
    feed.labels = @[@"Title",@"Artist",@"Album"];
    feed.artwork = [[UIGraphicsImageRenderer.alloc initWithSize:CGSizeMake(64,64) format:nil] imageWithActions:^(id ctx){
        [NSColor.orangeColor setFill]; NSRectFill(NSMakeRect(0,0,64,64));
        [NSColor.blueColor setFill]; NSRectFill(NSMakeRect(0,0,32,32));
    }];
    float spectrum[128], wave[256];
    for (int i=0;i<256;i++) { wave[i]=sinf(i*.125); spectrum[i%128]=.5+.4*sinf(i*.33); }
    for (SGPortShader *s in library.allValues) @autoreleasepool {
        if (s.lockStyle) continue; // WebKit cards are exercised by cards.sh, not Metal.
        if ([s.problem hasPrefix:@"Missing images:"]) { NSLog(@"SKIP %@ %@",s.name,s.problem); missing++; continue; }
        SGPortRenderer *r = s.problem ? nil : [[SGPortRenderer alloc] initWithShader:s];
        if (!r || r.problem) { NSLog(@"FAIL %@: %@",s.name,s.problem ?: r.problem); failed++; continue; }
        [r takeFeed:feed];
        [r takeSound:spectrum wave:wave];
        if (r.wantsWordAtlas) {
            atlases++;
            NSMutableArray *rows = [NSMutableArray array];
            for (int i=0;i<4;i++) {
                SGPortWord *a = [SGPortWord new], *b = [SGPortWord new];
                a.text = @"Say"; b.text = @"hello";
                a.start = (i-1)*2; a.end = b.start = a.start+.7; b.end = a.start+2;
                [rows addObject:@[a,b]];
            }
            [r takeLyricRows:rows timing:2];
            if ([s.name hasPrefix:@"Depth"]) {
                NSData *sung = render(r,1.2,YES);
                for (NSArray *row in rows) for (SGPortWord *word in row) word.text = @"XXXX";
                [r takeLyricRows:rows timing:2];
                NSData *other = render(r,1.2,YES);
                assert(sung && other && ![sung isEqual:other]);
                NSLog(@"%@ responds to changed lyrics at fixed time",s.name);
            }
        }
        if (s.linePass) {
            SGPortLine *wrap = checkWrappedLyrics(r, s.manifest);
            if ([s.name isEqual:@"Motion Edit"]) {
                SGPortLineRecord record = wrap.record;
                record.rect = (simd_float4){17,78,122,70};
                record.index = record.singing = 1;
                record.end = record.sungEnd = 2;
                record.lineTiming = 2;
                wrap.record = record;
                r.lines = @[wrap];
                MTLTextureDescriptor *bg = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                    width:160 height:224 mipmapped:NO];
                bg.usage = MTLTextureUsageRenderTarget;
                r.backdrop = [r.device newTextureWithDescriptor:bg];
                r.stagePixels = CGRectMake(0,64,160,100);
                for (NSNumber *cue in @[@1.15, @1.35, @1.7]) {
                    NSData *frame = render(r, cue.floatValue, YES);
                    assert(frame.length == 160*224*4);
                    const uint8_t *pixels = frame.bytes;
                    int upper = 0, lower = 0;
                    for (int y=78; y<148; y++) for (int x=0; x<160; x++) {
                        if (pixels[(y*160+x)*4+3] < 32) continue;
                        if (y < 113) upper++; else lower++;
                    }
                    NSLog(@"Motion Edit %@s: %d / %d visible pixels", cue, upper, lower);
                    assert(upper > 50 && lower > 50 && upper < 5600 && lower < 5600);
                }
                r.backdrop = nil;
            }
            lyrics++;
            r.lines = @[fixture(r.device,s.manifest)];
        }
        else player++;
        if (r.feedback) feedback++;
        if (s.backgroundPass) {
            backgrounds++;
            MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                width:160 height:224 mipmapped:NO];
            d.storageMode = MTLStorageModeShared;
            d.usage = MTLTextureUsageRenderTarget;
            r.backdrop = [r.device newTextureWithDescriptor:d];
            r.stagePixels = CGRectMake(0,64,160,96);
            NSData *stage = render(r,1.2,YES);
            NSMutableData *bg = [NSMutableData dataWithLength:160*224*4];
            [r.backdrop getBytes:bg.mutableBytes bytesPerRow:640 fromRegion:MTLRegionMake2D(0,0,160,224) mipmapLevel:0];
            NSData *blank = [NSMutableData dataWithLength:stage.length];
            assert(stage && [render(r,1.2,NO) isEqual:blank]);
            assert(!memcmp(stage.bytes,blank.bytes,64*640) && !memcmp(stage.bytes+160*640,blank.bytes,64*640));
            // Some styles paint the glyphs exclusively through the line map.
            if ([stage isEqual:blank]) {
                NSMutableData *empty = bg.mutableCopy;
                [r.backdrop getBytes:empty.mutableBytes bytesPerRow:640 fromRegion:MTLRegionMake2D(0,0,160,224) mipmapLevel:0];
                assert(![bg isEqual:empty]);
            }
            r.backdrop = nil;
        }
        if ([s.manifest[@"uses"] containsObject:@"lineMap"]) maps++;
        NSData *a = render(r,.3,YES), *b = render(r,1.2,YES);
        if (a && b && ![a isEqual:b]) changed++;
        else NSLog(@"STATIC %@",s.name);
        if (!a || !b || [b isEqual:[NSMutableData dataWithLength:b.length]] ||
            (s.linePass && [b isEqual:render(r,1.2,NO)])) {
            NSLog(@"FAIL %@: blank, missing line or GPU error",s.name);
            failed++;
        }
    }
    NSLog(@"Word atlases %lu, missing image packages %lu",atlases,missing);
    NSLog(@"Packages %lu, player %lu, lyrics %lu, feedback %lu, backgrounds %lu, maps %lu, changed %lu, failures %lu",
        library.count,player,lyrics,feedback,backgrounds,maps,changed,failed);
    return failed || !(player+lyrics);
} }
