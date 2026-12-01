import { mkdir, writeFile } from 'fs/promises'
import path from 'path'

// Arquivos públicos gravados no disco da VM e servidos pelo nginx em /arquivos/ (substitui o Vercel Blob).
const DIR = process.env.ARQUIVOS_DIR ?? '/home/vcechella/hormone-arquivos'
const BASE = (process.env.NEXT_PUBLIC_SITE_URL ?? 'https://www.hormoneecosystem.com').replace(/\/$/, '')

type Dados = Buffer | ArrayBuffer | Uint8Array | Blob | string

async function paraBuffer(dados: Dados): Promise<Buffer> {
  if (typeof dados === 'string') return Buffer.from(dados)
  if (Buffer.isBuffer(dados)) return dados
  if (dados instanceof Uint8Array) return Buffer.from(dados)
  if (dados instanceof ArrayBuffer) return Buffer.from(new Uint8Array(dados))
  return Buffer.from(new Uint8Array(await dados.arrayBuffer()))
}

export function caminhoSeguro(nome: string): string {
  const limpo = nome.split('/').map(p => p.normalize('NFKD').replace(/[^\w.-]+/g, '-')).filter(p => p && p !== '.' && p !== '..').join('/')
  if (!limpo) throw new Error('nome de arquivo inválido')
  return limpo
}

// Mesma assinatura usada do Vercel Blob: put(nome, dados, opções) → { url }.
export async function put(nome: string, dados: Dados, _opcoes?: { access?: string; contentType?: string; allowOverwrite?: boolean }): Promise<{ url: string; pathname: string }> {
  const rel = caminhoSeguro(nome)
  const destino = path.join(DIR, rel)
  await mkdir(path.dirname(destino), { recursive: true })
  await writeFile(destino, await paraBuffer(dados))
  return { url: `${BASE}/arquivos/${rel.split('/').map(encodeURIComponent).join('/')}`, pathname: rel }
}
