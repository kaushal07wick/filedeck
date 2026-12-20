// Render FreeUI's published CSS layers once. FileDeck composes them with native text and motion.
import { webkit } from "playwright"
import { resolve } from "node:path"
import { pathToFileURL } from "node:url"

const root = resolve(process.argv[2])
const out = "Sources/FileDeck/Artwork"
const browser = await webkit.launch({ headless: true })
try {
  const page = await browser.newPage({ viewport: { width: 400, height: 400 }, deviceScaleFactor: 3 })
  await page.route(/^https?:/, route => route.abort())
  async function open(name) {
    await page.goto(pathToFileURL(resolve(root, name + ".html")).href)
    await page.evaluate(() => document.fonts.ready)
  }
  async function capture(name, container, css) {
    const style = await page.addStyleTag({ content: css })
    await page.locator(container).screenshot({
      path: out + "/" + name + ".png", omitBackground: true, animations: "disabled"
    })
    await style.evaluate(node => node.remove())
  }

  await open("material-texture")
  const card = ".clean-folder-card"
  await capture("TextureBack", card, card + "__files," + card + "__face { visibility:hidden }")
  await capture("TexturePocket", card, card + "__back," + card + "__files," + card + "__face > * { visibility:hidden }")
  await capture("TexturePaper", card + "__file:first-child",
    card + "__back," + card + "__face," + card + "__file:not(:first-child) { visibility:hidden }")

  await open("glass")
  await page.addStyleTag({ content: 'body.glass-preview{background:transparent}.glass-folder{font-size:2px}.folder-label{display:none}' })
  for (const [name, visible] of [
    ["Glass", "*"], ["GlassBack", ".folder-back,.folder-tab"],
    ["GlassPage", ".sheet-back"], ["GlassPaper", ".sheet-front"], ["GlassCover", ".folder-cover"]
  ]) {
    await capture(name, ".glass-folder", ".folder-icon > span:not(:is(" + visible + ")) {visibility:hidden}")
  }
} finally {
  await browser.close()
}
