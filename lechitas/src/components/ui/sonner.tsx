"use client";
import { Toaster as Sonner, type ToasterProps } from "sonner";

function Toaster(props: ToasterProps) {
  return (
    <Sonner
      // Arriba: abajo tapaba la barra de pestañas y había que esperar a que se fuera.
      position="top-center"
      offset={{ top: "calc(env(safe-area-inset-top) + 12px)" }}
      mobileOffset={{ top: "calc(env(safe-area-inset-top) + 8px)" }}
      toastOptions={{ classNames: { toast: "!rounded-2xl !font-bold" } }}
      style={
        {
          "--normal-bg": "var(--foreground)",
          "--normal-text": "var(--background)",
          "--normal-border": "transparent",
        } as React.CSSProperties
      }
      {...props}
    />
  );
}

export { Toaster };
