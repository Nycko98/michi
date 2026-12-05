import type { Metadata, Viewport } from "next";
import "@fontsource-variable/nunito";
import { Toaster } from "@/components/ui/sonner";
import "./globals.css";
import { SCRIPT_TEMA } from "@/features/lechitas/tema";

export const metadata: Metadata = {
  title: "Michi",
  description: "Todo sobre Michi: tomas, cuidados e hitos, compartido en familia.",
  appleWebApp: { capable: true, title: "Michi", statusBarStyle: "default" },
};

export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#fff7f9" },
    { media: "(prefers-color-scheme: dark)", color: "#1c1218" },
  ],
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="es" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: SCRIPT_TEMA }} />
      </head>
      <body className="min-h-dvh">
        {children}
        <Toaster />
      </body>
    </html>
  );
}
