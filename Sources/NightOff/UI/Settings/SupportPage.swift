// Night Off. © 2026 Karat. All rights reserved. See LICENSE.md.

import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Why and what for. The addresses are one step further, in a sheet.
struct SupportPage: View {
    let settings: Settings
    @UIState private var showsNetworks = false
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            CupSign(size: 32)
                .foregroundStyle(palette.onText.color)
                .frame(width: 72, height: 72)
                .background(palette.on.gradient, in: Circle())
                .padding(.top, 36)
            Text(verbatim: L("Coffee for the developer"))
                .font(.system(size: 23, weight: .bold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 20)
            Text(verbatim: L("I made an app that helps people fall asleep. I made it at night. The irony reached me towards morning."))
                .font(.system(size: 14))
                .lineSpacing(4)
                .padding(.top, 14)
            Text(verbatim: L("Night Off is free: no subscriptions, no ads, no paid features, and I want to keep it that way. If it has been useful to you, buy me a coffee. One cup is roughly three bugs fixed and one new one."))
                .font(.system(size: 13))
                .lineSpacing(4)
                .foregroundStyle(palette.secondary.color)
                .padding(.top, 12)
            Button { showsNetworks = true } label: { Text(verbatim: L("Buy me a coffee")) }
                .buttonStyle(StartButtonStyle(height: 40, wide: false))
                .padding(.top, 22)
            Text(verbatim: L("If not, that is fine: everything works anyway. I will sulk quietly and not for long."))
                .font(.system(size: 12))
                .lineSpacing(2)
                .foregroundStyle(palette.secondary.color)
                .padding(.top, 16)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showsNetworks) {
            Themed(settings: settings) { SupportSheet { showsNetworks = false } }
        }
    }
}

/// First the network, then its address.
struct SupportSheet: View {
    let close: () -> Void
    @UIState private var network: SupportNetwork?
    @Environment(\.palette) private var palette

    init(network: SupportNetwork? = nil, close: @escaping () -> Void) {
        self.close = close
        _network = UIState(initialValue: network)
    }

    var body: some View {
        SheetFace {
            if let network {
                AddressStep(network: network, back: { self.network = nil }, close: close)
            } else {
                list
            }
        }
    }

    @ViewBuilder private var list: some View {
        Text(verbatim: L("Which network shall I pour it in?")).font(.system(size: 17, weight: .bold)).accessibilityAddTraits(.isHeader)
        Text(verbatim: L("Choose the same network as in your wallet."))
            .font(.system(size: 13))
            .foregroundStyle(palette.secondary.color)
            .padding(.top, 5)
        VStack(spacing: 6) {
            ForEach(SupportNetwork.all) { item in
                Button { network = item } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: item.name).font(.system(size: 13.5, weight: .semibold))
                            Text(verbatim: item.coins.joined(separator: ", ")).font(.system(size: 12)).foregroundStyle(palette.secondary.color)
                        }
                        Spacer()
                        Image(systemName: "chevron.forward").font(.system(size: 12, weight: .semibold))
                    }
                }
                .buttonStyle(RowButtonStyle())
            }
        }
        .padding(.top, 15)
        HStack {
            Spacer()
            Button(action: close) { Text(verbatim: L("Close")) }
                .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
                .keyboardShortcut(.cancelAction)
        }
        .padding(.top, 16)
    }

    private struct RowButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration) }

        private struct Face: View {
            let configuration: Configuration
            @Environment(\.palette) private var palette
            @Environment(\.isFocused) private var isFocused
            @UIState private var isHovered = false

            var body: some View {
                let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
                configuration.label
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background((configuration.isPressed ? palette.buttonPressed : isHovered ? palette.buttonHover : palette.button).color, in: shape)
                    .overlay { if palette.increased { shape.strokeBorder(palette.line.color, lineWidth: 1) } }
                    .focusRing(shape, isFocused)
                    .contentShape(shape)
                    .onHover { isHovered = $0 }
            }
        }
    }
}

private struct AddressStep: View {
    let network: SupportNetwork
    let back: () -> Void
    let close: () -> Void
    @UIState private var isCopied = false
    @UIState private var forget: Task<Void, Never>?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: network.coins.joined(separator: ", ")).font(.system(size: 18, weight: .bold)).accessibilityAddTraits(.isHeader)
            Text(verbatim: L("Network: %@", network.name)).font(.system(size: 13)).foregroundStyle(palette.secondary.color).padding(.top, 4)
            QRPicture(text: network.address).padding(.top, 12)
            Text(verbatim: network.address)
                .font(.system(size: 12.5, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .textSelection(.enabled)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(palette.field.color, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                // An address is written from left to right in every language.
                .environment(\.layoutDirection, .leftToRight)
                .padding(.top, 12)
            Button(action: copy) {
                HStack(spacing: 7) {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc").font(.system(size: 12, weight: .medium)).frame(width: 14)
                    Text(verbatim: isCopied ? L("Copied, thank you!") : L("Copy address"))
                }
            }
            .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
            .padding(.top, 12)
            Text(verbatim: warning)
                .font(.system(size: 12))
                .lineSpacing(1)
                .foregroundStyle(palette.secondary.color)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        HStack {
            Button(action: back) { Text(verbatim: L("Back")) }
            Spacer()
            Button(action: close) { Text(verbatim: L("Done")) }.keyboardShortcut(.cancelAction)
        }
        .buttonStyle(ChipButtonStyle(height: 32, wide: false, bordered: true))
        .padding(.top, 14)
    }

    private var warning: String {
        let coins = network.coins.formatted(.list(type: .or).locale(Loc.locale))
        let warning = L("Send only %1$@ and only over the %2$@ network. A transfer over another network cannot be returned.", coins, network.shortName)
        guard let note = network.note else { return warning }
        // Chinese and Japanese put no space between sentences.
        return warning + (["ja", "zh-Hans", "zh-Hant"].contains(Loc.code) ? "" : " ") + L(note)
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(network.address, forType: .string)
        isCopied = true
        forget?.cancel()
        forget = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if !Task.isCancelled { isCopied = false }
        }
    }
}

/// Dark on white in every theme, with the empty margin the scanners need.
private struct QRPicture: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Group {
            if let image = QRCode.image(for: text) {
                Image(nsImage: image).resizable().interpolation(.none).antialiased(false)
            }
        }
        .frame(width: 180, height: 180)
        .padding(16)
        .background(Color.white, in: shape)
        .overlay { if !palette.theme.isDark { shape.strokeBorder(palette.line.color, lineWidth: 1) } }
        .accessibilityElement()
        .accessibilityAddTraits(.isImage)
        .accessibilityLabel(Text(verbatim: L("QR code with the address")))
    }
}

@MainActor
enum QRCode {
    private static var ready: [String: NSImage] = [:]

    static func image(for text: String) -> NSImage? {
        if let image = ready[text] { return image }
        let generator = CIFilter.qrCodeGenerator()
        generator.message = Data(text.utf8)
        generator.correctionLevel = "M"
        let colors = CIFilter.falseColor()
        colors.inputImage = generator.outputImage
        colors.color0 = CIColor(red: 0x14 / 255, green: 0x10 / 255, blue: 0x3A / 255)
        colors.color1 = CIColor.white
        guard let output = colors.outputImage, let picture = CIContext().createCGImage(output, from: output.extent) else { return nil }
        let image = NSImage(cgImage: picture, size: output.extent.size)
        ready[text] = image
        return image
    }
}
