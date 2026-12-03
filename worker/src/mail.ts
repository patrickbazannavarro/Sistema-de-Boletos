import fs from 'node:fs/promises'
import path from 'node:path'

export interface MailMessage { to: string; subject: string; html: string; text?: string }
export interface MailProvider { send(msg: MailMessage): Promise<void>; name: string }

export class ConsoleMailProvider implements MailProvider {
  name = 'console'
  async send(msg: MailMessage) {
    console.log('\n[MAIL:CONSOLE]', JSON.stringify({ to: msg.to, subject: msg.subject, text: msg.text, html: msg.html.slice(0, 500) }, null, 2))
  }
}

export class FileMailProvider implements MailProvider {
  name = 'file'
  private filePath: string
  constructor(filePath: string) { this.filePath = filePath }
  async send(msg: MailMessage) {
    await fs.mkdir(path.dirname(this.filePath), { recursive: true })
    const entry = `\n--- ${new Date().toISOString()} ---\nTO: ${msg.to}\nSUBJECT: ${msg.subject}\n${msg.text || ''}\n${msg.html}\n`
    await fs.appendFile(this.filePath, entry, 'utf8')
    console.log('[MAIL:FILE]', msg.to, msg.subject)
  }
}

export class SmtpMailProvider implements MailProvider {
  name = 'smtp'
  async send(msg: MailMessage) {
    // Adaptador listo: requiere instalar nodemailer y configurar SMTP_*.
    // Se implementa carga dinámica para no fallar si no está instalado.
    const nodemailer = await (Function('return import("nodemailer")')() as Promise<any>).catch(() => null)
    if (!nodemailer) throw new Error('Instala nodemailer para usar SMTP: npm i nodemailer')
    const transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST, port: Number(process.env.SMTP_PORT || 587),
      auth: process.env.SMTP_USER ? { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS } : undefined,
    })
    await transporter.sendMail({ from: process.env.MAIL_FROM, to: msg.to, subject: msg.subject, html: msg.html, text: msg.text })
  }
}

export class ResendMailProvider implements MailProvider {
  name = 'resend'
  async send(msg: MailMessage) {
    const key = process.env.RESEND_API_KEY
    if (!key) throw new Error('Falta RESEND_API_KEY')
    const res = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ from: process.env.MAIL_FROM, to: msg.to, subject: msg.subject, html: msg.html }),
    })
    if (!res.ok) throw new Error(`Resend error ${res.status}: ${await res.text()}`)
  }
}

export function getMailProvider(): MailProvider {
  const p = (process.env.MAIL_PROVIDER || 'console').toLowerCase()
  if (p === 'file') return new FileMailProvider(process.env.MAIL_FILE_PATH || './tmp/emails.log')
  if (p === 'smtp') return new SmtpMailProvider()
  if (p === 'resend') return new ResendMailProvider()
  return new ConsoleMailProvider()
}
