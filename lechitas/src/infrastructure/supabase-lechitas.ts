import type { LechitasRepositorio, Cuidador } from "@/application/ports";
import type { Bebe, CambiosToma, NuevaToma, Toma } from "@/domain/toma";
import { supabase } from "./supabase-client";

type FilaToma = { id: string; bebe_id: string; tomada_en: string; ml: number; aprox: boolean; registrado_por: string | null };
const COLS = "id, bebe_id, tomada_en, ml, aprox, registrado_por";

const aToma = (r: FilaToma): Toma => ({
  id: r.id,
  bebeId: r.bebe_id,
  tomadaEn: new Date(r.tomada_en),
  ml: r.ml,
  aprox: r.aprox,
  registradoPor: r.registrado_por,
});

function ok<T>(res: { data: T; error: { message: string } | null }): T {
  if (res.error) throw new Error(res.error.message);
  return res.data;
}

export const supabaseLechitas: LechitasRepositorio = {
  async aceptarInvitaciones() {
    ok(await supabase().rpc("lechitas_aceptar_invitaciones"));
  },

  async misBebes() {
    const rows = ok(await supabase().from("lechitas_bebes").select("id, nombre, nacimiento, meta_ml, zona_horaria").order("created_at"));
    return (rows ?? []).map((r): Bebe => ({
      id: r.id,
      nombre: r.nombre,
      nacimiento: r.nacimiento,
      metaMl: r.meta_ml,
      zonaHoraria: r.zona_horaria,
    }));
  },

  async tomas(bebeId) {
    const out: Toma[] = [];
    const PAGE = 1000;
    for (let from = 0; ; from += PAGE) {
      const rows = ok(
        await supabase()
          .from("lechitas_tomas")
          .select(COLS)
          .eq("bebe_id", bebeId)
          .order("tomada_en")
          .range(from, from + PAGE - 1),
      ) as FilaToma[];
      out.push(...rows.map(aToma));
      if (rows.length < PAGE) break;
    }
    return out;
  },

  async anotar(t: NuevaToma) {
    const row = ok(
      await supabase()
        .from("lechitas_tomas")
        .insert({ bebe_id: t.bebeId, tomada_en: t.tomadaEn.toISOString(), ml: t.ml, aprox: t.aprox })
        .select(COLS)
        .single(),
    );
    return aToma(row as FilaToma);
  },

  async editar(id: string, c: CambiosToma) {
    const patch: Record<string, unknown> = {};
    if (c.tomadaEn) patch.tomada_en = c.tomadaEn.toISOString();
    if (c.ml !== undefined) patch.ml = c.ml;
    if (c.aprox !== undefined) patch.aprox = c.aprox;
    const row = ok(await supabase().from("lechitas_tomas").update(patch).eq("id", id).select(COLS).single());
    return aToma(row as FilaToma);
  },

  async borrar(id) {
    ok(await supabase().from("lechitas_tomas").delete().eq("id", id));
  },

  async restaurar(t) {
    const row = ok(
      await supabase()
        .from("lechitas_tomas")
        .insert({
          id: t.id,
          bebe_id: t.bebeId,
          tomada_en: t.tomadaEn.toISOString(),
          ml: t.ml,
          aprox: t.aprox,
          registrado_por: t.registradoPor,
        })
        .select(COLS)
        .single(),
    );
    return aToma(row as FilaToma);
  },

  async cambiarMeta(bebeId, metaMl) {
    ok(await supabase().from("lechitas_bebes").update({ meta_ml: metaMl }).eq("id", bebeId));
  },

  async cuidadores(bebeId) {
    const rows = ok(await supabase().from("lechitas_cuidadores").select("user_id, nombre").eq("bebe_id", bebeId));
    return (rows ?? []).map((r): Cuidador => ({ userId: r.user_id, nombre: r.nombre }));
  },

  async cambiarMiNombre(bebeId, nombre) {
    const { data } = await supabase().auth.getUser();
    ok(
      await supabase()
        .from("lechitas_cuidadores")
        .update({ nombre })
        .eq("bebe_id", bebeId)
        .eq("user_id", data.user?.id ?? ""),
    );
  },

  async invitaciones(bebeId) {
    const rows = ok(await supabase().from("lechitas_invitaciones").select("email").eq("bebe_id", bebeId));
    return (rows ?? []).map((r) => r.email as string);
  },

  async invitar(bebeId, email) {
    ok(await supabase().from("lechitas_invitaciones").insert({ bebe_id: bebeId, email: email.trim().toLowerCase() }));
  },

  async quitarInvitacion(bebeId, email) {
    ok(await supabase().from("lechitas_invitaciones").delete().eq("bebe_id", bebeId).eq("email", email));
  },

  escucharCambios(bebeId, alCambiar) {
    const ch = supabase()
      .channel(`lechitas-tomas-${bebeId}`)
      .on("postgres_changes", { event: "*", schema: "public", table: "lechitas_tomas", filter: `bebe_id=eq.${bebeId}` }, () => alCambiar())
      .subscribe();
    return () => {
      supabase().removeChannel(ch);
    };
  },
};
