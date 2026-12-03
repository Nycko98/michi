"use client";

import { useEffect, useState } from "react";
import { ScanFace } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Logo } from "./logo";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { authRepo as auth } from "@/application/use-lechitas";

type Paso = "cargando" | "invalido" | "form" | "face" | "listo";

/** Alta de cuenta con link de un solo uso: elegir usuario y contraseña, luego Face ID. */
export function Alta() {
  const [token] = useState(() => new URLSearchParams(window.location.search).get("t") ?? "");
  const [info, setInfo] = useState<{ nombre: string; bebe: string } | null>(null);
  const [paso, setPaso] = useState<Paso>("cargando");
  const [usuario, setUsuario] = useState("");
  const [p1, setP1] = useState("");
  const [p2, setP2] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);

  useEffect(() => {
    auth.altaInfo(token).then((i) => {
      setInfo(i);
      setPaso(i ? "form" : "invalido");
    });
  }, [token]);

  const crear = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    if (p1 !== p2) return setError("Las contraseñas no coinciden.");
    if (p1.length < 8) return setError("La contraseña debe tener al menos 8 caracteres.");
    setOcupado(true);
    try {
      await auth.alta(token, usuario.trim().toLowerCase(), p1);
      window.history.replaceState(null, "", "/alta");
      setPaso("face");
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setOcupado(false);
    }
  };

  const activarFace = async () => {
    setError(null);
    setOcupado(true);
    try {
      await auth.registrarPasskey();
      setPaso("listo");
    } catch (err) {
      const m = (err as Error).message;
      if (m !== "Se canceló.") setError(m);
    } finally {
      setOcupado(false);
    }
  };

  const ir = () => window.location.replace("/");

  return (
    <main className="mx-auto grid min-h-dvh w-full max-w-sm content-center gap-6 px-5">
      <div className="text-center">
        <Logo />
        <h1 className="mt-3 text-3xl font-black">Michi</h1>
      </div>

      {paso === "cargando" && <p className="text-center text-muted-foreground">Cargando…</p>}

      {paso === "invalido" && (
        <div className="grid gap-3 text-center">
          <p>Este link no es válido, ya se usó o expiró. Pide uno nuevo.</p>
          <Button variant="secondary" onClick={ir}>
            Ir a entrar
          </Button>
        </div>
      )}

      {paso === "form" && info && (
        <form onSubmit={crear} className="grid gap-3">
          <p className="text-center">
            Hola <b>{info.nombre}</b>. Crea tu cuenta para el registro de <b>{info.bebe}</b>.
          </p>
          <div className="grid gap-1.5">
            <Label htmlFor="a-usuario">Usuario</Label>
            <Input
              id="a-usuario"
              autoComplete="username"
              autoCapitalize="none"
              autoCorrect="off"
              spellCheck={false}
              placeholder="ej: nico"
              value={usuario}
              onChange={(e) => setUsuario(e.target.value.toLowerCase().replace(/\s/g, ""))}
              required
            />
            <span className="text-xs text-muted-foreground">Minúsculas, números, punto o guion. 3 a 30 caracteres.</span>
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="a-p1">Contraseña</Label>
            <Input id="a-p1" type="password" autoComplete="new-password" value={p1} onChange={(e) => setP1(e.target.value)} required />
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="a-p2">Repite la contraseña</Label>
            <Input id="a-p2" type="password" autoComplete="new-password" value={p2} onChange={(e) => setP2(e.target.value)} required />
          </div>
          {error && <p className="text-sm font-bold text-destructive">{error}</p>}
          <Button size="lg" type="submit" disabled={ocupado}>
            {ocupado ? "Creando…" : "Crear cuenta"}
          </Button>
        </form>
      )}

      {paso === "face" && (
        <div className="grid gap-3 text-center">
          <p className="font-extrabold">¡Cuenta creada!</p>
          <p className="text-muted-foreground">Activa Face ID para entrar con un toque, sin escribir la contraseña.</p>
          {error && <p className="text-sm font-bold text-destructive">{error}</p>}
          <Button size="lg" className="h-14 rounded-2xl text-lg font-black" onClick={activarFace} disabled={ocupado}>
            <ScanFace className="size-6" /> {ocupado ? "Verificando…" : "Activar Face ID"}
          </Button>
          <Button variant="ghost" onClick={ir}>
            Ahora no
          </Button>
        </div>
      )}

      {paso === "listo" && (
        <div className="grid gap-3 text-center">
          <p className="font-extrabold">Face ID activado ✓</p>
          <Button size="lg" onClick={ir}>
            Ir al registro
          </Button>
        </div>
      )}
    </main>
  );
}
