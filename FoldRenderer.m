#import "FoldRenderer.h"
#import <Metal/Metal.h>

static NSString * const kDGFoldShader =
@"#include <metal_stdlib>\n"
@"using namespace metal;\n"
@"struct VOut { float4 position [[position]]; float2 uv; };\n"
@"vertex VOut dg_vertex(uint id [[vertex_id]]) {\n"
@" const float2 p[6]={float2(-1,-1),float2(1,-1),float2(-1,1),float2(-1,1),float2(1,-1),float2(1,1)};\n"
@" VOut o; o.position=float4(p[id],0,1); o.uv=float2((p[id].x+1)*0.5,(1-p[id].y)*0.5); return o; }\n"
@"fragment float4 dg_fragment(VOut in [[stage_in]], texture2d<float> image [[texture(0)]], constant float &angleDegrees [[buffer(0)]], constant float2 &size [[buffer(1)]]) {\n"
@" constexpr sampler s(coord::normalized,address::clamp_to_edge,filter::linear);\n"
@" float turn=clamp(abs(angleDegrees)/180.0,0.0,1.0); if(turn<0.0005) return image.sample(s,in.uv);\n"
@" float tilt=min(turn*1.57079632679,0.942477796); float hinge=angleDegrees>=0.0?1.0:0.0;\n"
@" float d=abs(in.uv.x-hinge); float side=hinge>0.5?-1.0:1.0;\n"
@" float3 glass=float3(hinge+side*d*cos(tilt),in.uv.y,d*sin(tilt));\n"
@" float3 eye=float3(0.5,0.5,2.9); float depth=eye.z-glass.z; if(depth<=0.001) return float4(0,0,0,1);\n"
@" float t=eye.z/depth; float2 hit=eye.xy+(glass.xy-eye.xy)*t; float gap=glass.z; float radius=gap*0.095;\n"
@" if(any(hit < -radius)||any(hit > 1.0+radius)) return float4(0,0,0,1);\n"
@" float3 color=float3(0); const int taps=20; const float golden=2.39996323;\n"
@" float rot=fract(sin(dot(in.uv,float2(12.9898,78.233)))*43758.5453)*6.2831853;\n"
@" for(int i=0;i<taps;i++){float r=radius*sqrt((float(i)+0.5)/float(taps));float a=float(i)*golden+rot;float2 off=r*float2(cos(a),sin(a));color+=image.sample(s,hit+off).rgb;}\n"
@" color/=float(taps); color*=max(0.0,1.0-gap*0.65);\n"
@" float edge=pow(d,1.6)*sin(tilt); color*=1.0-0.16*edge;\n"
@" float reflection=exp(-pow((d-0.70)/0.28,2.0))*sin(tilt); color+=float3(0.82,0.86,0.90)*reflection*0.018;\n"
@" float fade=smoothstep(0.20,1.0,d)*turn; color*=1.0-0.68*fade; return float4(color,1.0); }\n";

@interface DGFoldRenderer ()
@property (nonatomic, strong) id<MTLDevice> device;
@property (nonatomic, strong) id<MTLCommandQueue> commandQueue;
@property (nonatomic, strong) id<MTLRenderPipelineState> pipeline;
@property (nonatomic, strong, readwrite) id<MTLTexture> texture;
@property (nonatomic, readwrite) MTKView *view;
@end

@implementation DGFoldRenderer
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self=[super init])) {
        _device=MTLCreateSystemDefaultDevice();
        if (!_device) return nil;
        _commandQueue=[_device newCommandQueue];
        NSError *error=nil;
        id<MTLLibrary> library=[_device newLibraryWithSource:kDGFoldShader options:nil error:&error];
        if (!library) { NSLog(@"[DuoGlass] Metal shader compile failed: %@",error); return nil; }
        MTLRenderPipelineDescriptor *descriptor=[MTLRenderPipelineDescriptor new];
        descriptor.vertexFunction=[library newFunctionWithName:@"dg_vertex"];
        descriptor.fragmentFunction=[library newFunctionWithName:@"dg_fragment"];
        descriptor.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
        _pipeline=[_device newRenderPipelineStateWithDescriptor:descriptor error:&error];
        if (!_pipeline) { NSLog(@"[DuoGlass] Metal pipeline failed: %@",error); return nil; }

        _view=[[MTKView alloc] initWithFrame:frame device:_device];
        _view.delegate=self;
        _view.framebufferOnly=YES;
        _view.enableSetNeedsDisplay=YES;
        _view.paused=YES;
        _view.opaque=YES;
        _view.backgroundColor=UIColor.blackColor;
        _view.clearColor=MTLClearColorMake(0,0,0,1);
        _view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
        _view.userInteractionEnabled=NO;
    }
    return self;
}
- (void)updateSnapshot:(UIImage *)image {
    if (!image.CGImage) return;
    MTKTextureLoader *loader=[[MTKTextureLoader alloc] initWithDevice:self.device];
    NSError *error=nil;
    self.texture=[loader newTextureWithCGImage:image.CGImage options:@{
        MTKTextureLoaderOptionSRGB:@NO,
        MTKTextureLoaderOptionTextureUsage:@(MTLTextureUsageShaderRead)
    } error:&error];
    if (error) NSLog(@"[DuoGlass] Texture upload failed: %@",error);
    [self.view setNeedsDisplay];
}
- (void)setAngleDegrees:(CGFloat)value {
    _angleDegrees=value;
    [self.view setNeedsDisplay];
}
- (void)drawInMTKView:(MTKView *)view {
    if (!self.texture || !self.pipeline) return;
    MTLRenderPassDescriptor *pass=view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable=view.currentDrawable;
    if (!pass || !drawable) return;
    id<MTLCommandBuffer> command=[self.commandQueue commandBuffer];
    id<MTLRenderCommandEncoder> encoder=[command renderCommandEncoderWithDescriptor:pass];
    [encoder setRenderPipelineState:self.pipeline];
    [encoder setFragmentTexture:self.texture atIndex:0];
    float angle=(float)self.angleDegrees;
    vector_float2 size={(float)self.texture.width,(float)self.texture.height};
    [encoder setFragmentBytes:&angle length:sizeof(angle) atIndex:0];
    [encoder setFragmentBytes:&size length:sizeof(size) atIndex:1];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6];
    [encoder endEncoding];
    [command presentDrawable:drawable];
    [command commit];
}
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {}
@end
