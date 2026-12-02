// The WCAG contrast ratio of two CSS colors, in the page. A canvas turns any CSS color into sRGB.
export const contrast = (page, fg, bg) =>
  page.evaluate(
    ([fg, bg]) => {
      const ctx = document.createElement('canvas').getContext('2d')
      const lum = color => {
        ctx.clearRect(0, 0, 1, 1)
        ctx.fillStyle = color
        ctx.fillRect(0, 0, 1, 1)
        const [r, g, b] = [...ctx.getImageData(0, 0, 1, 1).data].map(c => {
          const v = c / 255
          return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4
        })
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
      }
      const [a, b] = [lum(fg), lum(bg)].sort((x, y) => y - x)
      return (a + 0.05) / (b + 0.05)
    },
    [fg, bg],
  )

// The color of a translucent CSS color on top of another color, as an rgb() string.
export const composite = (page, top, bottom) =>
  page.evaluate(
    ([top, bottom]) => {
      const ctx = document.createElement('canvas').getContext('2d')
      ctx.fillStyle = bottom
      ctx.fillRect(0, 0, 1, 1)
      ctx.fillStyle = top
      ctx.fillRect(0, 0, 1, 1)
      const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
      return `rgb(${r}, ${g}, ${b})`
    },
    [top, bottom],
  )
