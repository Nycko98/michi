import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Michi",
    short_name: "Michi",
    description: "Todo sobre Michi: tomas, cuidados e hitos, compartido en familia.",
    start_url: "/",
    display: "standalone",
    background_color: "#fff7f9",
    theme_color: "#e5577e",
    lang: "es-CL",
    icons: [
      { src: "/icon-192.png", sizes: "192x192", type: "image/png" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
  };
}
