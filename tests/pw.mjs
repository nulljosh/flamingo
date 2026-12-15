// Playwright from this repo's node_modules (CI), or from epiphany's on Joshua's Macs. Always the real Chrome.
import { createRequire } from "node:module"
import { homedir } from "node:os"
import { existsSync } from "node:fs"
import { fileURLToPath } from "node:url"
const root = [fileURLToPath(new URL("..", import.meta.url)), `${homedir()}/Documents/Code/epiphany/`, `${homedir()}/Documents/Josh/Code/epiphany/`].find(d => existsSync(`${d}node_modules/playwright`))
if (!root) throw new Error("Playwright not found: npm install --no-save playwright")
export const { chromium, devices } = createRequire(`${root}package.json`)("playwright")
