"use client";

import { useEffect, useState } from "react";
import { ScanFace } from "lucide-react";
import { browserSupportsWebAuthn } from "@simplewebauthn/browser";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { authRepo as auth } from "@/application/use-lechitas";

export function Login({ onEntrar }: { onEntrar: () => void }) {
  const [usuario, setUsuario] = useState("");
  const [password, setPassword] = useState("");
  const [ocupado, setOcupado] = useState<"pass" | "face" | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [puedePasskey, setPuedePasskey] = useState(false);

  useEffect(() => {
    queueMicrotask(() => setPuedePasskey(browserSupportsWebAuthn()));
  }, []);

  const entrar = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setOcupado("pass");
    try {
      await auth.login(usuario, password);
      onEntrar();
    } catch (err) {
      setError((err as Error).message);
    } finally {
      setOcupado(null);
    }
  };

  const conFace = async () => {
    setError(null);
    setOcupado("face");
    try {
      await auth.loginPasskey();
      onEntrar();
    } catch (err) {
      const m = (err as Error).message;
      if (m !== "Se canceló.") setError(m);
    } finally {
      setOcupado(null);
    }
  };

  return (
    <main className="mx-auto grid min-h-dvh w-full max-w-sm content-center gap-6 px-5">
      <div className="text-center">
        <div className="text-5xl">🍼</div>
        <h1 className="mt-2 text-3xl font-black">Lechitas</h1>
        <p className="text-muted-foreground">Registro de tomas, compartido en familia.</p>
      </div>

      {puedePasskey && (
        <Button size="lg" className="h-14 rounded-2xl text-lg font-black" onClick={conFace} disabled={!!ocupado}>
          <ScanFace className="size-6" /> {ocupado === "face" ? "Verificando…" : "Entrar con Face ID"}
        </Button>
      )}

      <form onSubmit={entrar} className="grid gap-3">
        {puedePasskey && <p className="text-center text-sm text-muted-foreground">o con tu usuario</p>}
        <div className="grid gap-1.5">
          <Label htmlFor="usuario">Usuario</Label>
          <Input
            id="usuario"
            autoComplete="username webauthn"
            autoCapitalize="none"
            autoCorrect="off"
            spellCheck={false}
            value={usuario}
            onChange={(e) => setUsuario(e.target.value)}
            required
          />
        </div>
        <div className="grid gap-1.5">
          <Label htmlFor="password">Contraseña</Label>
          <Input
            id="password"
            type="password"
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            required
          />
        </div>
        {error && <p className="text-sm font-bold text-destructive">{error}</p>}
        <Button size="lg" variant={puedePasskey ? "secondary" : "default"} type="submit" disabled={!!ocupado}>
          {ocupado === "pass" ? "Entrando…" : "Entrar"}
        </Button>
      </form>
    </main>
  );
}
