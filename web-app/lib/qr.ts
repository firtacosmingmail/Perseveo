import QRCode from "qrcode";
import { SITE_URL } from "@/lib/site";

/** The page the desktop QR code opens: this site, which shows a phone its store. */
export const QR_TARGET = `${SITE_URL}/?utm_source=website&utm_medium=qr`;

/**
 * A QR code as SVG path data. Synchronous and server-only (the page renders
 * it at build time), so the qrcode package never reaches the browser.
 */
export function qrPath(text: string): { size: number; d: string } {
  const qr = QRCode.create(text, { errorCorrectionLevel: "M" });
  const size = qr.modules.size;
  let d = "";
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      if (qr.modules.get(x, y)) d += `M${x} ${y}h1v1h-1z`;
    }
  }
  return { size, d };
}
