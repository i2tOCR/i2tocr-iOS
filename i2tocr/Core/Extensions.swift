//
//  Extensions.swift
//  i2tocr
//
//  Created by baner on 5/14/26.
//

import SwiftUI

// MARK: - Colors
extension Color {
    static let tlPrimary       = Color(hex: "#6C5CE7")   // Violet
    static let tlPrimaryLight  = Color(hex: "#A29BFE")
    static let tlPrimaryDark   = Color(hex: "#4834D4")
    static let tlAccent        = Color(hex: "#00CEC9")   // Teal
    static let tlBackground    = Color(hex: "#0D0D1A")   // Deep dark
    static let tlSurface       = Color(hex: "#16162A")
    static let tlSurface2      = Color(hex: "#1E1E35")
    static let tlText          = Color(hex: "#F0F0FF")
    static let tlTextSecondary = Color(hex: "#8888AA")
    static let tlSuccess       = Color(hex: "#00B894")
    static let tlError         = Color(hex: "#FF6B6B")

    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}

// MARK: - Typography
struct TLFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    private init(_ size: CGFloat, weight: Font.Weight, design: Font.Design, relativeTo style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }

    static func display(_ size: CGFloat) -> Self {
        Self(size, weight: .bold, design: .rounded, relativeTo: .title)
    }
    static func heading(_ size: CGFloat) -> Self {
        Self(size, weight: .semibold, design: .rounded, relativeTo: .headline)
    }
    static func body(_ size: CGFloat) -> Self {
        Self(size, weight: .regular, design: .rounded, relativeTo: .body)
    }
    static func mono(_ size: CGFloat) -> Self {
        Self(size, weight: .regular, design: .monospaced, relativeTo: .body)
    }
}

// MARK: - ViewModifiers
struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.tlSurface2.opacity(0.85))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.tlPrimaryLight.opacity(0.4), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    )
            )
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(TLFont.heading(16))
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(
                        LinearGradient(
                            colors: [Color.tlPrimary, Color.tlPrimaryDark],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }
}
