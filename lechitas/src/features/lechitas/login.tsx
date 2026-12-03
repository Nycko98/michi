"use client";

import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

export function Login({ onEnviar }: { onEnviar: (email: string) => Promise<void> }) {
  const [email, setEmail] = useState("");
  const [estado, setEstado] = useState<"idle" | "enviando" | "enviado">("idle");
  const [error, setError] = useState<string | null>(null);

  const enviar = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setEstado("enviando");
    try {
      await onEnviar(email);
      setEstado("enviado");
    } catch (err) {
      setError((err as Error).message);
      setEstado("idle");
    }
  };

  return (
    <main className="mx-auto grid min-h-dvh max-w-sm place-content-center gap-6 px-5">
      <div className="text-center">
        <div className="text-5xl">🍼</div>
        <h1 className="mt-2 text-3xl font-black">Lechitas</h1>
        <p className="text-muted-foreground">Registro de tomas, compartido en familia.</p>
      </div>
      {estado === "enviado" ? (
        <div className="rounded-3xl bg-muted p-5 text-center">
          <p className="font-extrabold">Revisa tu correo</p>
          <p className="text-sm text-muted-foreground">
            Te enviamos un link a <b>{email}</b>. Ábrelo en este mismo teléfono para entrar.
          </p>
          <Button variant="ghost" className="mt-3" onClick={() => setEstado("idle")}>
            Usar otro correo
          </Button>
        </div>
      ) : (
        <form onSubmit={enviar} className="grid gap-3">
          <Label htmlFor="email">Tu correo</Label>
          <Input
            id="email"
            type="email"
            required
            autoComplete="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="correo@ejemplo.com"
          />
          {error && <p className="text-sm font-bold text-destructive">{error}</p>}
          <Button size="lg" type="submit" disabled={estado === "enviando"}>
            {estado === "enviando" ? "Enviando…" : "Enviarme el link"}
          </Button>
        </form>
      )}
    </main>
  );
}
