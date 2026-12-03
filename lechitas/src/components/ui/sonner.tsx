"use client";
import { Toaster as Sonner, type ToasterProps } from "sonner";

function Toaster(props: ToasterProps) {
  return (
    <Sonner
      position="bottom-center"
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
