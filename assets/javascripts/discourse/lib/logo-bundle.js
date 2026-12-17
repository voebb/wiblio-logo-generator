import { LOGO_PRESETS } from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-presets";
import {
  downloadBlob,
  logoBlob,
  renderLogo,
} from "discourse/plugins/wiblio-logo-generator/discourse/lib/logo-renderer";

export function presetWidth(output) {
  return output === "icon" ? 512 : 2048;
}

export function presetFilename(id, output, mode) {
  return `wiblio-${id}-${output}-${mode}`;
}

export async function downloadPresetBundle(id, model) {
  const files = [];
  for (const mode of ["light", "dark"]) {
    for (const output of ["logo", "icon"]) {
      const rendered = renderLogo(
        { ...LOGO_PRESETS[id], preset: id, output, mode },
        model
      );
      for (const format of ["svg", "png"]) {
        const blob = await logoBlob(rendered, format, presetWidth(output));
        files.push({
          name: `${presetFilename(id, output, mode)}.${format}`,
          bytes: new Uint8Array(await blob.arrayBuffer()),
        });
      }
    }
  }
  downloadBlob(archive(files), `wiblio-${id}.zip`);
}

/* eslint-disable no-bitwise -- ZIP headers require the IEEE CRC-32 bit operations. */
function crc32(bytes) {
  let crc = 0xffffffff;
  for (const byte of bytes) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit++) {
      crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
    }
  }
  return ~crc >>> 0;
}
/* eslint-enable no-bitwise */

// ZIP32, stored entries. These eight small, fixed-name files need no server
// round trip, and the raster images are already compressed.
function archive(files) {
  const content = [];
  const directory = [];
  const encoder = new TextEncoder();
  let offset = 0;
  let directorySize = 0;

  for (const { name, bytes } of files) {
    const filename = encoder.encode(name);
    const local = new DataView(new ArrayBuffer(30));
    local.setUint32(0, 0x04034b50, true);
    local.setUint16(4, 20, true);
    local.setUint16(12, 0x21, true); // Earliest DOS date, 1980-01-01.
    local.setUint32(14, crc32(bytes), true);
    local.setUint32(18, bytes.length, true);
    local.setUint32(22, bytes.length, true);
    local.setUint16(26, filename.length, true);
    content.push(local, filename, bytes);

    const entry = new DataView(new ArrayBuffer(46));
    entry.setUint32(0, 0x02014b50, true);
    entry.setUint16(4, 20, true);
    new Uint8Array(entry.buffer, 6, 26).set(new Uint8Array(local.buffer, 4));
    entry.setUint32(42, offset, true);
    directory.push(entry, filename);
    directorySize += entry.byteLength + filename.length;
    offset += local.byteLength + filename.length + bytes.length;
  }

  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true);
  end.setUint16(8, files.length, true);
  end.setUint16(10, files.length, true);
  end.setUint32(12, directorySize, true);
  end.setUint32(16, offset, true);
  return new Blob([...content, ...directory, end], { type: "application/zip" });
}
