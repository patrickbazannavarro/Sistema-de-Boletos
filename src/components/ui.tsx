import { cn } from '@/lib/utils'
import type { ButtonHTMLAttributes, InputHTMLAttributes, PropsWithChildren } from 'react'

export function Button({className,...props}:ButtonHTMLAttributes<HTMLButtonElement>){
  return <button className={cn('inline-flex items-center justify-center rounded-md bg-sky-600 px-4 py-2 text-sm font-medium text-white hover:bg-sky-700 disabled:opacity-50',className)} {...props}/>
}
export function Input({className,...props}:InputHTMLAttributes<HTMLInputElement>){
  return <input className={cn('w-full rounded-md border border-slate-300 bg-white px-3 py-2 text-sm dark:bg-slate-900 dark:border-slate-700',className)} {...props}/>
}
export function Select({className,children,...props}:any){
  return <select className={cn('w-full rounded-md border border-slate-300 bg-white px-3 py-2 text-sm dark:bg-slate-900 dark:border-slate-700',className)} {...props}>{children}</select>
}
export function Card({className,children}:PropsWithChildren<{className?:string}>){
  return <div className={cn('rounded-xl border bg-white p-4 shadow-sm dark:bg-slate-900 dark:border-slate-800',className)}>{children}</div>
}
export function Badge({children,className}:{children:any;className?:string}){return <span className={cn('inline-flex rounded-full px-2 py-0.5 text-xs font-medium bg-slate-100 dark:bg-slate-800',className)}>{children}</span>}
export function Label({children}:{children:any}){return <label className="mb-1 block text-sm font-medium">{children}</label>}
