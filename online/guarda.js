// Onde as contas ficam: arquivo neste PC ou banco Postgres do Neon. Os dois têm ler(id) e gravar(lista).
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

export class Arquivo {
  constructor(arquivo) { this.arquivo = arquivo; this.mapa = new Map(); if (arquivo && existsSync(arquivo)) for (const c of JSON.parse(readFileSync(arquivo, 'utf8'))) this.mapa.set(c.id, c); } // arquivo estragado: melhor parar do que apagar as contas de todos
  async ler(id) { return this.mapa.get(id) || null; }
  async gravar(lista) { for (const c of lista) this.mapa.set(c.id, c); if (!this.arquivo) return; mkdirSync(dirname(this.arquivo), { recursive:true }); writeFileSync(this.arquivo+'.novo', JSON.stringify([...this.mapa.values()])); renameSync(this.arquivo+'.novo', this.arquivo); }
}

export class Neon { // SQL por HTTPS, o mesmo caminho do driver oficial @neondatabase/serverless; dispensa instalar pacote
  constructor(url, onde) { const u = new URL(url); this.url = url; this.onde = onde || `https://${u.hostname.replace(/^[^.]+\./, 'api.')}/sql`; }
  async sql(query, params = []) {
    const r = await fetch(this.onde, { method:'POST', headers:{ 'Content-Type':'application/json', 'Neon-Connection-String':this.url }, body:JSON.stringify({ query, params }), signal:AbortSignal.timeout(15000) });
    const m = await r.json().catch(() => ({})); if (!r.ok) throw new Error(`banco respondeu ${r.status}: ${m.message || ''}`); return m.rows;
  }
  preparar() { return this.sql('create table if not exists contas (id uuid primary key, dados jsonb not null, mudou timestamptz not null default now())'); }
  async ler(id) { if (!/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/.test(id)) return null; const [l] = await this.sql('select dados from contas where id = $1', [id]); return l ? (typeof l.dados === 'string' ? JSON.parse(l.dados) : l.dados) : null; }
  gravar(lista) { return this.sql("insert into contas (id, dados) select (c->>'id')::uuid, c from jsonb_array_elements($1::jsonb) c on conflict (id) do update set dados = excluded.dados, mudou = now()", [JSON.stringify(lista)]); }
}
