/**
 * Gives the file to the browser as a download. Make a blob from a writer, for example
 * `new Blob([toCsv(sheet)], { type: 'text/csv' })`.
 */
export function download(blob: Blob, filename: string): void {
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  link.style.display = 'none'
  document.body.append(link)
  try {
    link.click()
  } finally {
    link.remove()
    // The browser reads the URL after the click event, so release it in a later task.
    setTimeout(() => URL.revokeObjectURL(url), 0)
  }
}
