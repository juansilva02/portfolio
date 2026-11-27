import { expect, test } from './fixtures.js';

test.beforeEach(async ({ page }) => {
  await page.route('https://ipapi.co/country/', route => route.fulfill({ body: 'AR' }));
  await page.route('**/api/demo/config', route => route.fulfill({
    json: { enabled: true, google: true, email: true },
  }));
  await page.route('**/api/demo/status', route => route.fulfill({ json: { status: 'anonymous' } }));
  await page.goto('/demo');
  await page.getByLabel('Correo electrónico').fill('signup@example.test');
  await page.getByLabel('Nombre de tu empresa').fill('Empresa de prueba');
  await page.locator('#demo-industry').selectOption('Servicios profesionales y técnicos');
  await expect(page.locator('.iti__selected-dial-code')).toHaveText('+54');
});

for (const method of ['google', 'email']) {
  test(`demo signup submits a normalized phone with ${method}`, async ({ page }) => {
    await page.route('**/api/demo/start', route => route.fulfill({
      json: { url: `/demo?signup-test=${method}` },
    }));
    await page.getByLabel('Teléfono', { exact: true }).fill('9 11 2345 6789');
    const submitted = page.waitForRequest(request =>
      request.url().endsWith('/api/demo/start') && request.method() === 'POST');
    await page.getByRole('button', { name: method === 'google'
      ? 'Continuar con Google' : 'Crear demo con usuario y contraseña', exact: true }).click();
    const request = await submitted;
    expect(request.postDataJSON()).toMatchObject({
      phone: '+5491123456789', method, businessName: 'Empresa de prueba',
    });
    await expect(page).toHaveURL(new RegExp(`signup-test=${method}$`));
    await expect(page.getByRole('alert')).toHaveCount(0);
  });
}

test('demo signup rejects an invalid phone before starting Google', async ({ page }) => {
  const submissions = [];
  await page.route('**/api/demo/start', route => {
    submissions.push(route.request().postDataJSON());
    return route.fulfill({ status: 400, json: {} });
  });
  await page.getByLabel('Teléfono', { exact: true }).fill('123');
  await page.getByRole('button', { name: 'Continuar con Google', exact: true }).click();
  await expect(page.getByRole('alert')).toHaveText('Ingresá un teléfono válido para el país seleccionado.');
  expect(submissions).toEqual([]);
});

