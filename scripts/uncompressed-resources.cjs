// Local workaround for DevEco 5.0.5 when the optional image transcoder cannot load.
const childProcess = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const spawn = childProcess.spawn;
const outputRoot = path.resolve('entry', 'build') + path.sep;

childProcess.spawn = function (program, args, options) {
  if (path.basename(program).toLowerCase() !== 'restool.exe' || args[0] !== '-l' ||
      !path.resolve(args[1]).startsWith(outputRoot)) {
    return spawn.apply(this, arguments);
  }
  const config = JSON.parse(fs.readFileSync(args[1], 'utf8'));
  if (!config.compression || !path.resolve(config.compression).startsWith(outputRoot)) {
    return spawn.apply(this, arguments);
  }
  const settings = JSON.parse(fs.readFileSync(config.compression, 'utf8')).compression;
  if (settings.media.enable || settings.filters.length > 0) {
    return spawn.apply(this, arguments);
  }
  delete config.compression;
  const uncompressedConfig = args[1].replace(/\.json$/i, '.uncompressed.json');
  fs.writeFileSync(uncompressedConfig, JSON.stringify(config));
  return spawn.call(this, program, ['-l', uncompressedConfig], options);
};
