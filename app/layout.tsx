import type { Metadata } from "next"
import type { ReactNode } from "react"

import "./globals.css"

export const metadata: Metadata = {
  description: "Turn any photo into a beautifully animated Live Photo with AI.",
  openGraph: {
    description:
      "Turn any photo into a beautifully animated Live Photo with AI.",
    title: "Live Photo AI — Your photos, now alive.",
    type: "website",
  },
  title: "Live Photo AI — Your photos, now alive.",
}

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  )
}
