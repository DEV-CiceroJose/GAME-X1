// Onde as contas ficam: arquivo neste PC ou banco MongoDB (Atlas). Os dois têm ler(id) e gravar(lista).
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';

export class Arquivo {
  constructor(arquivo) { this.arquivo = arquivo; this.mapa = new Map(); if (arquivo && existsSync(arquivo)) for (const c of JSON.parse(readFileSync(arquivo, 'utf8'))) this.mapa.set(c.id, c); } // arquivo estragado: melhor parar do que apagar as contas de todos
  async ler(id) { return this.mapa.get(id) || null; }
  async gravar(lista) { for (const c of lista) this.mapa.set(c.id, c); if (!this.arquivo) return; mkdirSync(dirname(this.arquivo), { recursive:true }); writeFileSync(this.arquivo+'.novo', JSON.stringify([...this.mapa.values()])); renameSync(this.arquivo+'.novo', this.arquivo); }
}

export class Mongo {
  constructor(url, colecao = null) { this.url = url; this.contas = colecao; } // colecao: só nos testes
  async preparar() {
    const { MongoClient } = await import('mongodb'); this.cliente = new MongoClient(this.url, { serverSelectionTimeoutMS:8000, maxPoolSize:5 });
    await this.cliente.connect(); this.contas = this.cliente.db('brecha').collection('contas'); await this.contas.findOne({ _id:'' }); // falha já na abertura se a senha ou a liberação de acesso estiver errada
  }
  async ler(id) { const c = await this.contas.findOne({ _id:String(id) }); if (!c) return null; const { _id, ...d } = c; return d; }
  gravar(lista) { return this.contas.bulkWrite(lista.map(c => ({ replaceOne:{ filter:{ _id:c.id }, replacement:{ ...c, pecas:[...c.pecas] }, upsert:true } })), { ordered:false }); }
  fechar() { return this.cliente?.close(); }
}
