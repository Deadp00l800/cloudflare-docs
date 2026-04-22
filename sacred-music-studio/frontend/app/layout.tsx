import type { Metadata, Viewport } from "next"
import "./globals.css"

export const metadata: Metadata = {
  title: "Sacred Music Studio",
  description: "Analyze choral orchestrations and generate print-quality sheet music",
  manifest: "/manifest.json",
  appleWebApp: {
    capable: true,
    statusBarStyle: "default",
    title: "Sacred Music Studio",
  },
}

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <head>
        <meta name="apple-mobile-web-app-capable" content="yes" />
        <meta name="apple-mobile-web-app-status-bar-style" content="default" />
        <link rel="apple-touch-icon" href="/icon-192.png" />
      </head>
      <body>
        <header className="sticky top-0 z-10 bg-white/90 backdrop-blur border-b border-parchment-200 px-6 py-4 flex items-center gap-3">
          <span className="text-2xl">♪</span>
          <span className="font-serif text-xl font-semibold text-sacred-700">Sacred Music Studio</span>
        </header>
        <main className="max-w-4xl mx-auto px-4 py-8 pb-safe">
          {children}
        </main>
      </body>
    </html>
  )
}
