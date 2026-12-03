import { test, expect } from '@playwright/test'

test('home loads and shows search form', async ({ page }) => {
  await page.goto('/')
  await expect(page.getByRole('heading', { name: /encuentra tu próximo vuelo/i })).toBeVisible()
  await expect(page.getByRole('button', { name: /buscar/i })).toBeVisible()
})

test('login page loads', async ({ page }) => {
  await page.goto('/login')
  await expect(page.getByRole('heading', { name: /iniciar sesión/i })).toBeVisible()
  await expect(page.getByLabel(/correo/i)).toBeVisible()
})
