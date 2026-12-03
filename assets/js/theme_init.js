// Sets the theme before first paint, so a dark-theme visitor never sees a
// light flash. The root layout loads it without `defer`, right after the
// theme-color meta tag it updates. It is a file rather than an inline script
// because the Content-Security-Policy allows no inline scripts.
;(() => {
  const stored = localStorage.getItem("fugue-theme")
  const theme = stored ?? (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light")
  document.documentElement.setAttribute("data-theme", theme)
  const bar = document.querySelector('meta[name="theme-color"]')
  bar.setAttribute("content", bar.dataset[theme])
})()
