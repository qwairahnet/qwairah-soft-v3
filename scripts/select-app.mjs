import fs from 'fs';

const target = process.argv[2];
const configs = {
  soft: {
    appId: 'com.qwairah.soft',
    appName: 'قويره سوفت',
    webDir: 'apps/soft/www',
    server: { androidScheme: 'https' },
    android: { allowMixedContent: false }
  },
  generator: {
    appId: 'com.qwairah.generator',
    appName: 'مولد قويره سوفت',
    webDir: 'apps/generator/www',
    server: { androidScheme: 'https' },
    android: { allowMixedContent: false }
  }
};

if (!configs[target]) {
  console.error('الاستخدام: node scripts/select-app.mjs <soft|generator>');
  process.exit(1);
}

fs.writeFileSync('capacitor.config.json', JSON.stringify(configs[target], null, 2) + '\n');
console.log(`تم ضبط capacitor.config.json لتطبيق: ${configs[target].appName} (${configs[target].appId})`);
