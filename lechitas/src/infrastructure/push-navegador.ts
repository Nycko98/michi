// Web Push en el navegador: registro del service worker y suscripción.

export type EstadoPush = "no-soportado" | "instalar-primero" | "bloqueado" | "inactivo" | "activo";

const esIOS = () => /iPhone|iPad|iPod/.test(navigator.userAgent);
const instalada = () =>
  window.matchMedia("(display-mode: standalone)").matches || (navigator as Navigator & { standalone?: boolean }).standalone === true;

function claveAplicacion(base64: string) {
  const pad = "=".repeat((4 - (base64.length % 4)) % 4);
  const raw = atob((base64 + pad).replace(/-/g, "+").replace(/_/g, "/"));
  return Uint8Array.from(raw, (c) => c.charCodeAt(0));
}

async function clavePublica() {
  const r = await fetch("/api/push/clave");
  if (!r.ok) throw new Error("Las notificaciones no están configuradas.");
  return ((await r.json()) as { clave: string }).clave;
}

async function registro() {
  return navigator.serviceWorker.register("/sw.js", { scope: "/" });
}

export async function estadoPush(): Promise<EstadoPush> {
  if (!("serviceWorker" in navigator)) return esIOS() && !instalada() ? "instalar-primero" : "no-soportado";
  if (!("PushManager" in window) || !("Notification" in window)) return esIOS() && !instalada() ? "instalar-primero" : "no-soportado";
  if (Notification.permission === "denied") return "bloqueado";
  const reg = await registro();
  const sub = await reg.pushManager.getSubscription();
  return sub && Notification.permission === "granted" ? "activo" : "inactivo";
}

export async function activarPush() {
  const permiso = await Notification.requestPermission();
  if (permiso !== "granted") throw new Error("No se dio permiso para las notificaciones.");
  const reg = await registro();
  await navigator.serviceWorker.ready;
  const sub =
    (await reg.pushManager.getSubscription()) ??
    (await reg.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: claveAplicacion(await clavePublica()),
    }));
  const r = await fetch("/api/push", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(sub.toJSON()),
  });
  if (!r.ok) throw new Error("No se pudo guardar la suscripción.");
}

export async function desactivarPush() {
  const reg = await registro();
  const sub = await reg.pushManager.getSubscription();
  if (!sub) return;
  await fetch(`/api/push?endpoint=${encodeURIComponent(sub.endpoint)}`, { method: "DELETE" });
  await sub.unsubscribe();
}

export async function probarPush() {
  const r = await fetch("/api/push/prueba", { method: "POST" });
  if (!r.ok) throw new Error((await r.json().catch(() => ({}))).error ?? "No se pudo enviar.");
}
