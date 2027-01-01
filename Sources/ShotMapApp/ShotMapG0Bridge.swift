#if NFP_LIBMPV_COMPATIBILITY
import AppKit
import NextFramePlayerKit

@MainActor
enum ShotMapG0Bridge {
    static func open(source:URL,start:Double,runtime:CompatibilityRuntime?=nil,language:PlayerLanguage = .system,
                     onConfirmed:@escaping(HostFrameSelection)->Void)throws->CompatibilityWindow{
        try CompatibilityWindow.open(source:source,start:start,runtime:runtime,language:language,onConfirmed:onConfirmed)
    }
    /// Queue inspection is available before native storyboard generation.
    /// Only the editor's verified handoff enables the Use Frame action.
    static func openInspection(source:URL,runtime:CompatibilityRuntime?=nil,language:PlayerLanguage = .system)throws->CompatibilityWindow{
        let window=try open(source:source,start:0,runtime:runtime,language:language){_ in}
        window.panel.applyButton.isHidden=true
        return window
    }
    static func preview(_ selection:HostFrameSelection,id:Int)->CapturedFrame? {
        guard let image=selection.makeImage(),
              let jpeg=NSBitmapImageRep(cgImage:image).representation(using:.jpeg,properties:[.compressionFactor:0.95]) else{return nil}
        return CapturedFrame(id:id,time:selection.relativeSeconds,jpegData:jpeg,aspectRatio:Double(selection.width)/Double(selection.height))
    }
}

#endif
