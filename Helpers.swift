import CoreImage
import SwiftUI

@MainActor struct Mobile: View {
  @Environment(\.dismiss) private var dismiss
  let site: Website
  static func code(_ link: URL) -> NSImage? {
    guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
    f.setValue(Data(link.absoluteString.utf8), forKey: "inputMessage")
    f.setValue("M", forKey: "inputCorrectionLevel")
    guard let image = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 6, y: 6)),
      let cg = CIContext().createCGImage(image, from: image.extent)
    else { return nil }
    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
  }
  var body: some View {
    VStack(spacing: 16) {
      HStack {
        Text("在手机上注册").font(.title.bold())
        Spacer()
        GuideButton(.qr)
      }
      if let image = Self.code(site.signup) {
        Image(nsImage: image).interpolation(.none).resizable().frame(width: 270, height: 270)
          .padding(26).background(Color.white, in: RoundedRectangle(cornerRadius: 14)).spot(
            "qr.image")
      } else {
        Text("链接过长，无法生成二维码。请使用较短的注册网址。")
      }
      Text(site.id).font(.headline).spot("qr.domain")
      Text("二维码包含所收藏的完整注册链接。请核对域名后在自己的手机上打开。").multilineTextAlignment(.center)
      Button("完成") { dismiss() }.mainAction().formShortcut(.cancelAction).spot("qr.done")
    }.padding(25).frame(width: 410).background(Backdrop()).guided(.qr)
  }
}
