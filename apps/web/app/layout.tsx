import type { Metadata } from "next";
import "leaflet/dist/leaflet.css";
import "./globals.css";
import "./landing.css";

export const metadata: Metadata = {
  title: "HER-NET | People Around. Safety Within.",
  description: "HER-NET is a privacy-first safety network prototype connecting trusted people, consent-led responders and authorised incident coordination.",
  metadataBase: new URL("https://her-net-police-console.vercel.app"),
  openGraph: {
    title: "HER-NET | People Around. Safety Within.",
    description: "Explore the interactive prototype, Android testing build and restricted police operations portal.",
    url: "https://her-net-police-console.vercel.app",
    siteName: "HER-NET",
    type: "website",
  },
  robots: { index: true, follow: true },
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
