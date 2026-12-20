// Build a portable HTML file using only FileDeck's checked-in design and artwork.
import { readFileSync, writeFileSync, mkdirSync, watch } from 'node:fs'
import { createServer } from 'node:http'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('../', import.meta.url)))
const source = (name) => readFileSync('Design/' + name, 'utf8')
function build() {
  const notices = ['LICENSE', 'FreeUI-LICENSE.txt'].map((name) => readFileSync(name, 'utf8')).join('\n')
  const css = source('filedeck.css').replace(
    /\.\.\/Sources\/FileDeck\/Artwork\/\w+\.png/g,
    (path) => 'data:image/png;base64,' + readFileSync('Design/' + path).toString('base64')
  )
  const html = source('index.html')
    .replace('</head>', () => '<!--\n' + notices + '-->\n</head>')
    .replace('<link rel="stylesheet" href="filedeck.css">', () => '<style>' + css + '</style>')
    .replace(/<script src="(\w+\.js)"><\/script>/g, (_, file) => '<script>' + source(file) + '</script>')
  mkdirSync('dist', { recursive: true })
  writeFileSync('dist/FileDeck.html', html)
  return html
}

let page = build()
if (process.argv.includes('--serve')) {
  const clients = new Set()
  const refresh = '<script>new EventSource("/updates").onmessage = () => location.reload()</script>'
  createServer((req, res) => {
    if (req.url === '/') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' })
      res.end(page.replace('</body>', refresh + '</body>'))
    } else if (req.url === '/updates') {
      res.writeHead(200, { 'Content-Type': 'text/event-stream' })
      res.write(': ready\n\n')
      clients.add(res)
      res.on('close', () => clients.delete(res))
    } else {
      res.writeHead(404).end()
    }
  }).listen(4178, '127.0.0.1', () => console.log('FileDeck preview at http://127.0.0.1:4178/'))
  let timer
  watch('Design', () => {
    clearTimeout(timer)
    timer = setTimeout(() => {
      page = build()
      clients.forEach((res) => res.write('data: refresh\n\n'))
    }, 200)
  })
}
