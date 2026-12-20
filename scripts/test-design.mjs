// Run against the exported, offline snapshot with the same Playwright install as FreeUI.
import assert from 'node:assert/strict'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
import { firefox } from 'playwright'

const browser = await firefox.launch({ headless: true })
try {
  const page = await browser.newPage({ viewport: { width: 1090, height: 740 } })
  const errors = []
  page.on('pageerror', (error) => errors.push(error.message))
  page.on('request', (request) => {
    if (!request.url().startsWith('file:') && !request.url().startsWith('data:')) errors.push(request.url())
  })
  page.setDefaultTimeout(3000)
  const button = (name) => page.getByRole('button', { name, exact: true })
  const click = (name) => button(name).first().click()
  const action = (name) => page.locator(`[data-action="${name}"]:visible`).first().click()
  const snapshot = async (name) => {
    if (process.env.FILEDECK_SNAPSHOT) await page.screenshot({ path: `.build/${name}.png` })
  }
  const title = () => page.locator('.window-title').textContent()
  await page.goto(pathToFileURL(resolve('dist/FileDeck.html')).href)
  await page.waitForSelector('.grid .item')
  assert.equal(await page.locator('.item').count(), 25)
  await snapshot('design')
  const checkTheme = async (canvas, ink) => {
    const style = (selector, key) =>
      page
        .locator(selector)
        .first()
        .evaluate((el, property) => getComputedStyle(el)[property], key)
    for (const selector of ['#window', '#toolbar', '#inspector', '#status', '.search']) {
      assert.equal(await style(selector, 'backgroundColor'), canvas)
      assert.equal(await style(selector, 'color'), ink)
    }
    for (const selector of ['#places [aria-current]', '.item[aria-pressed="true"] .name']) {
      assert.equal(await style(selector, 'backgroundColor'), ink)
      assert.equal(await style(selector, 'color'), canvas)
    }
    await action('menu-more')
    await action('theme')
  }
  const black = 'rgb(0, 0, 0)',
    white = 'rgb(255, 255, 255)'
  await checkTheme(black, white)
  await snapshot('design-light')
  await checkTheme(white, black)
  await page.locator('#places [aria-current]').hover()
  assert(await page.locator('#sidebar').evaluate((el) => el.style.getPropertyValue('--reflection') !== ''))
  const glass = button('Coastal Study').locator('.glass')
  const background = await glass.evaluate((el) => getComputedStyle(el, '::after').backgroundImage)
  assert.match(background, /data:image\/png;base64,/)
  await glass.hover()
  await page.waitForTimeout(510)
  assert.equal(await glass.evaluate((el) => getComputedStyle(el, '::after').transform), 'none')
  assert.notEqual(await glass.evaluate((el) => getComputedStyle(el, '::before').transform), 'none')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await page.locator('#places [aria-current]').hover()
  assert.equal(await page.locator('#sidebar').evaluate((el) => el.style.getPropertyValue('--reflection')), '')
  await page.emulateMedia({ reducedMotion: 'no-preference' })
  await click('Brand Assets')
  assert.equal(await page.locator('#inspector strong').textContent(), 'Brand Assets')
  await page.keyboard.press('Space')
  await page.locator('dialog[open]').waitFor()
  await page.keyboard.press('Escape')
  await button('Coastal Study').dblclick()
  assert.equal(await title(), 'Coastal Study')
  await click('Back')
  assert.equal(await title(), 'Downloads')
  for (const name of ['Documents', 'Pictures', 'Downloads']) {
    await page.locator('#places').getByRole('button', { name, exact: true }).click()
    assert.equal(await title(), name)
  }
  await click('Material Texture')
  await page.locator('.grid .texture').first().hover()
  await page.waitForTimeout(510)
  await snapshot('design-material')
  await click('List')
  await action('order-Size')
  await snapshot('design-list')
  await click('Columns')
  await page.locator('.columns').getByRole('button', { name: 'Coastal Study' }).click()
  assert.equal(await page.locator('.children button').count(), 2)
  await snapshot('design-columns')
  await click('Glass icons')
  await page.getByRole('searchbox').fill('canyon')
  assert.equal(await page.locator('[data-item]').count(), 1)
  await page.keyboard.press('Escape')
  await action('menu-scope')
  await action('scope-Include subfolders')
  await page.getByRole('searchbox').fill('blue hour')
  assert.equal(await page.locator('[data-item]').count(), 1)
  await page.keyboard.press('Escape')
  await action('menu-new')
  await action('folder')
  await page.locator('dialog input').fill('Studio & Review')
  await page.keyboard.press('Enter')
  await button('Studio & Review').click()
  await page.keyboard.press('Enter')
  await page.locator('dialog input').fill('Print Proofs')
  await page.keyboard.press('Enter')
  await button('Print Proofs').waitFor()
  await click('Add to Shelf')
  await click('Shelf')
  await button('Print Proofs').waitFor()
  await click('Downloads')
  await action('menu-layout')
  await action('split')
  await snapshot('design-split')
  assert.equal(await page.locator('.pane').count(), 2)
  await page.locator('.pane').last().getByRole('button', { name: 'Projects' }).click()
  assert.equal(await title(), 'Documents')
  for (const [mode, count] of [
    ['stacked', 2],
    ['three', 3],
    ['four', 4]
  ]) {
    await action('menu-layout')
    await action(mode)
    assert.equal(await page.locator('.pane').count(), count)
  }
  await action('menu-layout')
  await action('single')
  await action('menu-new')
  await action('tab')
  assert.equal(await page.locator('#tabs>span').count(), 2)
  await action('close-1')
  await click('Downloads')
  await action('menu-more')
  await action('organize')
  await page.locator('#apply').click()
  await button('Images').first().waitFor()
  await page.reload()
  assert.equal(await button('Print Proofs').count(), 0)
  await page.setViewportSize({ width: 390, height: 740 })
  await page.reload()
  await snapshot('design-narrow')
  assert(await page.locator('.pane').evaluate((el) => el.scrollWidth <= el.clientWidth))
  assert.deepEqual(errors, [])
  console.log('FileDeck preview passed offline and interaction checks in Firefox.')
} finally {
  await browser.close()
}
