cat << 'EOF' > ~/kuraimi-channel.js
const { makeWASocket, useMultiFileAuthState, delay, DisconnectReason } = require('@whiskeysockets/baileys');
const https = require('https');
const pino = require('pino');

const TG_BOT_TOKEN = '8923157529:AAEnbtTUA6r117YLMyn83KKPgrOeEvs-TdI';
const TARGET_CHANNEL_ID = '-1003954820608';

const sentRefs = new Map();
let isReconnecting = false;

function tgPost(method, payload) {
    return new Promise((resolve) => {
        const body = JSON.stringify(payload);
        const req = https.request({
            hostname: 'api.telegram.org',
            port: 443,
            path: `/bot${TG_BOT_TOKEN}/${method}`,
            method: 'POST',
            headers: {
                'Content-Type': 'application/json',
                'Content-Length': Buffer.byteLength(body)
            },
            timeout: 15000
        }, (res) => {
            let data = '';
            res.on('data', chunk => { data += chunk; });
            res.on('end', () => {
                try {
                    resolve(JSON.parse(data));
                } catch (e) {
                    resolve({ ok: false });
                }
            });
        });

        req.on('error', () => resolve({ ok: false }));
        req.on('timeout', () => {
            req.destroy();
            resolve({ ok: false });
        });
        req.write(body);
        req.end();
    });
}

function parseKuraimiDeposit(text) {
    if (!text || typeof text !== 'string') return null;
    if (!text.includes('تم إيداع مبلغ')) return null;

    const amountMatch = text.match(/تم\s*إيداع\s*مبلغ\s*[:\-]?\s*(?:YER\s*)?(\d+(?:\.\d+)?)\s*(?:YER)?/i);
    const refMatch = text.match(/المرجع\s*[:\-]?\s*(\d{4,25})/);

    if (!amountMatch || !refMatch) return null;

    const rawAmount = amountMatch[1];
    const cleanAmount = rawAmount.includes('.') ? rawAmount.replace(/\.0+$/, '') : rawAmount;
    const refNumber = refMatch[1].trim();

    if (!cleanAmount || !refNumber) return null;

    return {
        refNumber,
        amount: cleanAmount,
        formatted: `${refNumber}/${cleanAmount}`
    };
}

async function sendDepositToChannel(formattedText) {
    return await tgPost('sendMessage', {
        chat_id: TARGET_CHANNEL_ID,
        text: formattedText
    });
}

function extractMessageText(m) {
    const msg = m?.message;
    if (!msg) return '';
    return (
        msg.conversation ||
        msg.extendedTextMessage?.text ||
        msg.ephemeralMessage?.message?.conversation ||
        msg.ephemeralMessage?.message?.extendedTextMessage?.text ||
        msg.viewOnceMessage?.message?.conversation ||
        msg.viewOnceMessage?.message?.extendedTextMessage?.text ||
        ''
    ).trim();
}

async function startKuraimiBot() {
    isReconnecting = false;
    const { state, saveCreds } = await useMultiFileAuthState('auth_info_baileys');

    const sock = makeWASocket({
        auth: state,
        logger: pino({ level: 'silent' }),
        browser: ['KuraimiNotifier', 'Chrome', '1.0.0'],
        markOnlineOnConnect: false
    });

    sock.ev.on('creds.update', saveCreds);

    sock.ev.on('connection.update', async (update) => {
        const { connection, lastDisconnect } = update;
        if (connection === 'open') {
            console.log("✅ مراقب رسائل (تم إيداع مبلغ) متصل بواتساب وجاهز للإرسال إلى القناة!");
        } else if (connection === 'close') {
            const statusCode = lastDisconnect?.error?.output?.statusCode;
            if (statusCode !== DisconnectReason.loggedOut && !isReconnecting) {
                isReconnecting = true;
                await delay(5000);
                startKuraimiBot();
            }
        }
    });

    sock.ev.on('messages.upsert', async ({ messages, type }) => {
        if (type !== 'notify') return;
        const m = messages.at(0);
        if (!m || !m.message) return;

        const remoteJid = m.key?.remoteJid || '';
        if (!remoteJid || remoteJid === 'status@broadcast') return;

        const text = extractMessageText(m);
        if (!text) return;

        const deposit = parseKuraimiDeposit(text);
        if (!deposit) return;

        const dedupKey = `${deposit.refNumber}/${deposit.amount}`;
        const prevTime = sentRefs.get(dedupKey);
        if (prevTime && Date.now() - prevTime < 60000) {
            return;
        }
        sentRefs.set(dedupKey, Date.now());

        console.log(`🏦 تم رصد إيداع: [${deposit.formatted}] من (${remoteJid})`);

        const tgRes = await sendDepositToChannel(deposit.formatted);
        if (tgRes && tgRes.ok) {
            console.log(`📤 تم إرسال [${deposit.formatted}] إلى القناة (${TARGET_CHANNEL_ID}) بنجاح.`);
        } else {
            console.error(`❌ فشل إرسال [${deposit.formatted}] إلى القناة (${TARGET_CHANNEL_ID}):`, tgRes);
        }
    });
}

process.on('uncaughtException', (err) => {
    console.error('💥 خطأ غير متوقع (uncaughtException):', err?.message || err);
});

process.on('unhandledRejection', (reason) => {
    console.error('💥 وعد مرفوض بدون معالجة (unhandledRejection):', reason);
});

startKuraimiBot();
EOF

rm -rf ~/auth_info_kuraimi && node -c ~/kuraimi-channel.js && pm2 restart kuraimi-channel --update-env && pm2 save && sleep 3 && pm2 logs kuraimi-channel --lines 20 --nostream
