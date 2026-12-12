cat << 'EOF' > ~/whatsapp-telegram.js
const { makeWASocket, useMultiFileAuthState, delay, DisconnectReason } = require('@whiskeysockets/baileys');
const http = require('http');
const https = require('https');
const pino = require('pino');

const mikrotikConfig = {
    host: '192.168.26.223',
    user: 'da1234567',
    password: '715001123',
    port: 94
};

// إعدادات بوت وقناة الاستعلام عن الكروت
const TG_BOT_TOKEN = '8019076845:AAHfTs-I75McYaH36wZ4BqmAbM2c_8Z9A_k';
const CHANNEL_CHAT_ID = '-1006067911296';
const WA_PAIRING_PHONE = '+967771096572';
const TELEGRAM_BOT_URL = 'https://t.me/qwairah_net_bot';

// إعدادات بوت وقناة إشعارات الإيداع (بنك الكريمي)
const KURAIMI_TG_BOT_TOKEN = '8923157529:AAEnbtTUA6r117YLMyn83KKPgrOeEvs-TdI';
const KURAIMI_CHANNEL_ID = '-1003954820608';

const WAIT_TIMEOUT_MS = 60000;
const WAITING_MESSAGE = '⏳ جاري الاستعلام عن رصيدك، يرجى الانتظار...';

const pendingRequests = new Map();
const sentKuraimiRefs = new Map();
let lastUpdateId = 0;
let isReconnecting = false;
let pollingStarted = false;

function tgRequest(method, params = {}) {
    return new Promise((resolve) => {
        const query = new URLSearchParams(params).toString();
        const url = `/bot${TG_BOT_TOKEN}/${method}${query ? `?${query}` : ''}`;

        const req = https.request({
            hostname: 'api.telegram.org',
            port: 443,
            path: url,
            method: 'GET',
            timeout: 15000
        }, (res) => {
            let data = '';
            res.on('data', chunk => {
                data += chunk;
            });
            res.on('end', () => {
                try {
                    resolve(JSON.parse(data));
                } catch (e) {
                    resolve({ ok: false, result: null });
                }
            });
        });

        req.on('error', () => resolve({ ok: false, result: null }));
        req.on('timeout', () => {
            req.destroy();
            resolve({ ok: false, result: null });
        });
        req.end();
    });
}

function kuraimiTgPost(method, payload) {
    return new Promise((resolve) => {
        const body = JSON.stringify(payload);
        const req = https.request({
            hostname: 'api.telegram.org',
            port: 443,
            path: `/bot${KURAIMI_TG_BOT_TOKEN}/${method}`,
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
    return await kuraimiTgPost('sendMessage', {
        chat_id: KURAIMI_CHANNEL_ID,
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

async function sendToChannel(text) {
    return await tgRequest('sendMessage', {
        chat_id: CHANNEL_CHAT_ID,
        text
    });
}

function getOutOfNetworkMessage() {
    return `⚠️ تنبيه: نحن حالياً خارج نطاق الشبكة المحلية.\n\nللاستعلام عن رصيدك ارسل رقم الكرت حقك في برنامج التيليجرام اضغط علئ هذا الرابط \n\n ${TELEGRAM_BOT_URL}`;
}

function getQuotedMsg(reqInfo) {
    if (!reqInfo || !reqInfo.sourceMsg || !reqInfo.sourceMsg.key) return null;
    const rawMsg = reqInfo.sourceMsg;
    return {
        key: {
            remoteJid: rawMsg.key.remoteJid,
            fromMe: Boolean(rawMsg.key.fromMe),
            id: rawMsg.key.id,
            ...(rawMsg.key.participant ? { participant: rawMsg.key.participant } : {})
        },
        message: rawMsg.message
    };
}

async function reactToCustomerMsg(sock, reqInfo, emoji) {
    if (!reqInfo || !reqInfo.waSender || !reqInfo.sourceMsg?.key) return;
    try {
        await sock.sendMessage(reqInfo.waSender, {
            react: {
                text: emoji,
                key: reqInfo.sourceMsg.key
            }
        });
    } catch (e) {
        console.error("⚠️ تعذر التفاعل على رسالة العميل:", e?.message || e);
    }
}

async function replyToCustomerMsg(sock, reqInfo, text) {
    if (!reqInfo || !reqInfo.waSender) return false;
    const quotedObj = getQuotedMsg(reqInfo);
    const payload = { text };
    const opts = {};
    if (quotedObj) {
        opts.quoted = quotedObj;
    }
    await sock.sendMessage(reqInfo.waSender, payload, opts);
    return true;
}

async function deliverReplyToWhatsApp(sock, cardNumber, replyText) {
    const reqInfo = pendingRequests.get(cardNumber);
    if (!reqInfo) return false;

    if (reqInfo.timer) clearTimeout(reqInfo.timer);
    pendingRequests.delete(cardNumber);

    try {
        await replyToCustomerMsg(sock, reqInfo, replyText);
        await reactToCustomerMsg(sock, reqInfo, '✅');
        console.log(`📤 تم إرسال رد القناة للكرت [${cardNumber}] إلى واتساب (${reqInfo.waSender})`);
        return true;
    } catch (err) {
        console.error(`❌ فشل إرسال الرد إلى واتساب للكرت [${cardNumber}]:`, err?.message || err);
        return false;
    }
}

async function pollChannelReplies(sock) {
    while (true) {
        try {
            const res = await tgRequest('getUpdates', {
                offset: lastUpdateId + 1,
                timeout: 10,
                allowed_updates: JSON.stringify(['channel_post', 'edited_channel_post', 'message'])
            });

            if (res && res.ok && Array.isArray(res.result)) {
                const latestRepliesByCard = new Map();

                for (const upd of res.result) {
                    if (typeof upd.update_id === 'number') {
                        lastUpdateId = Math.max(lastUpdateId, upd.update_id);
                    }

                    const msg = upd.channel_post || upd.edited_channel_post || upd.message;
                    if (!msg) continue;

                    const text = (msg.text || msg.caption || '').trim();
                    if (!text) continue;

                    const chatIdStr = String(msg.chat?.id || '');
                    if (chatIdStr !== String(CHANNEL_CHAT_ID)) continue;

                    if (/^\d{6,15}$/.test(text) && pendingRequests.has(text)) continue;

                    let matchedCard = null;
                    for (const card of pendingRequests.keys()) {
                        if (text.includes(card)) {
                            matchedCard = card;
                            break;
                        }
                    }

                    if (!matchedCard && pendingRequests.size > 0) {
                        for (const [card, info] of pendingRequests.entries()) {
                            if (Date.now() - info.createdAt <= WAIT_TIMEOUT_MS + 10000) {
                                matchedCard = card;
                                break;
                            }
                        }
                    }

                    if (matchedCard) {
                        latestRepliesByCard.set(matchedCard, text);
                    }
                }

                for (const [card, lastText] of latestRepliesByCard.entries()) {
                    await deliverReplyToWhatsApp(sock, card, lastText);
                }
            }
        } catch (err) {
            console.error("⚠️ خطأ في مراقبة ردود القناة:", err?.message || err);
        }
        await delay(1500);
    }
}

function fetchAPI(path, method = "GET", body = null) {
    return new Promise((resolve) => {
        const auth = Buffer.from(`${mikrotikConfig.user}:${mikrotikConfig.password}`).toString("base64");
        const bodyData = body ? JSON.stringify(body) : '';
        const options = {
            hostname: mikrotikConfig.host,
            port: mikrotikConfig.port,
            path: `/rest/${path}`,
            method,
            headers: {
                "Authorization": `Basic ${auth}`,
                "Content-Type": "application/json",
                ...(bodyData ? { "Content-Length": Buffer.byteLength(bodyData) } : {})
            }
        };

        const req = http.request(options, (res) => {
            let resData = '';
            res.on('data', chunk => {
                resData += chunk;
            });
            res.on('end', () => {
                try {
                    if (res.statusCode === 200 || res.statusCode === 201) {
                        resolve({ ok: true, data: JSON.parse(resData), networkError: false });
                    } else {
                        resolve({ ok: false, data: null, networkError: false });
                    }
                } catch (e) {
                    resolve({ ok: false, data: null, networkError: false });
                }
            });
        });

        req.on('error', () => resolve({ ok: false, data: null, networkError: true }));
        req.setTimeout(5000, () => {
            req.destroy();
            resolve({ ok: false, data: null, networkError: true });
        });

        if (bodyData) req.write(bodyData);
        req.end();
    });
}

function formatSize(b) {
    const bigB = BigInt(b || 0);
    if (bigB >= 1073741824n) return `${(Number(bigB * 100n / 1073741824n) / 100).toFixed(2)} جيجا بايت`;
    if (bigB >= 1048576n) return `${(Number(bigB * 100n / 1048576n) / 100).toFixed(2)} ميجا بايت`;
    return `${Number(bigB / 1024n)} كيلو بايت`;
}

function parseSec(str) {
    if (!str) return 0;
    const s = String(str);
    let w = 0, d = 0, h = 0, m = 0, sec = 0;
    const wM = s.match(/(\d+)w/), dM = s.match(/(\d+)d/), hM = s.match(/(\d+)h/), mM = s.match(/(\d+)m/), sM = s.match(/(\d+)s/);
    if (wM) w = parseInt(wM[1], 10);
    if (dM) d = parseInt(dM[1], 10);
    if (hM) h = parseInt(hM[1], 10);
    if (mM) m = parseInt(mM[1], 10);
    if (sM) sec = parseInt(sM[1], 10);
    if (!wM && !dM && !hM && !mM && !sM) return parseInt(s, 10) || 0;
    return (w * 604800) + (d * 86400) + (h * 3600) + (m * 60) + sec;
}

function formatTime(sec) {
    if (!sec || sec <= 0) return "0 ثانية";
    const days = Math.floor(sec / 86400);
    const hours = Math.floor((sec % 86400) / 3600);
    const mins = Math.floor((sec % 3600) / 60);
    const secs = sec % 60;
    const parts = [];
    if (days > 0) parts.push(`${days} يوم`);
    if (hours > 0) parts.push(`${hours} ساعة`);
    if (mins > 0) parts.push(`${mins} دقيقة`);
    if (secs > 0 || parts.length === 0) parts.push(`${secs} ثانية`);
    return parts.join(" و ");
}

function formatEndTime(rawEnd) {
    try {
        if (!rawEnd) return "غير مفعل";
        const datePart = rawEnd.substring(0, 10);
        const timePart = rawEnd.substring(11, 16);
        let hNum = parseInt(timePart.substring(0, 2), 10) || 0;
        const mPart = timePart.substring(3, 5);
        const ap = hNum >= 12 ? "مساءً" : "صباحاً";
        if (hNum > 12) hNum -= 12;
        if (hNum === 0) hNum = 12;
        const yNum = datePart.substring(0, 4);
        const mNum = datePart.substring(5, 7);
        const dNum = parseInt(datePart.substring(8, 10), 10);
        const monthsMap = {
            "01": "يناير", "02": "فبراير", "03": "مارس", "04": "أبريل",
            "05": "مايو", "06": "يونيو", "07": "يوليو", "08": "أغسطس",
            "09": "سبتمبر", "10": "أكتوبر", "11": "نوفمبر", "12": "ديسمبر"
        };
        return `${hNum}:${mPart} ${ap} | ${dNum} ${monthsMap[mNum] || ""} ${yNum}م`;
    } catch (e) {
        return rawEnd;
    }
}

async function queryMikrotik(cardQuery) {
    try {
        const cleanCard = cardQuery.trim();
        console.log(`🔍 جاري الاستعلام عن الكرت من الميكروتك: [${cleanCard}]`);

        const usersRes = await fetchAPI('user-manager/user');
        if (usersRes.networkError) {
            console.log("⚠️ تعذر الوصول إلى الميكروتك (خارج نطاق الشبكة).");
            return { status: 'unreachable' };
        }

        const umUsers = usersRes.data;
        const umUser = umUsers && Array.isArray(umUsers)
            ? umUsers.find(u => (u.name || '').trim() === cleanCard)
            : null;

        if (!umUser) {
            return {
                status: 'ok',
                message: `❌ عذراً رقم الكرت (${cleanCard}) خاطئ أو غير مصحوب أو غير موجود`
            };
        }

        const sharedUsers = umUser['shared-users'] || '1';
        let profileName = '';

        const userProfilesRes = await fetchAPI('user-manager/user-profile');
        const userProfiles = userProfilesRes.ok ? userProfilesRes.data : null;
        const upRec = userProfiles && Array.isArray(userProfiles)
            ? userProfiles.find(up => (up.user || '').trim() === cleanCard)
            : null;

        if (upRec && upRec.profile) {
            profileName = upRec.profile;
        } else {
            profileName = umUser.group || umUser.profile || 'الافتراضي';
        }

        let limitBytesTotal = 0n;
        let uptimeLimitSec = 0;
        let validitySec = 0;

        const pLimsRes = await fetchAPI('user-manager/profile-limitation');
        const pLims = pLimsRes.ok ? pLimsRes.data : null;
        const pLim = pLims && Array.isArray(pLims)
            ? pLims.find(l => (l.profile || '').trim() === profileName)
            : null;

        if (pLim && pLim.limitation) {
            const limitationsRes = await fetchAPI('user-manager/limitation');
            const limitations = limitationsRes.ok ? limitationsRes.data : null;
            const limObj = limitations && Array.isArray(limitations)
                ? limitations.find(l => (l.name || '').trim() === pLim.limitation)
                : null;

            if (limObj) {
                const limitBytes = BigInt(limObj['limit-bytes-total'] || limObj['transfer-limit'] || 0);
                const limitGw = BigInt(limObj['transfer-limit-gigawords'] || limObj['limit-bytes-total-gigawords'] || 0);
                limitBytesTotal = (limitGw * 4294967296n) + limitBytes;
                if (limObj['uptime-limit'] || limObj['limit-uptime']) {
                    uptimeLimitSec = parseSec(limObj['uptime-limit'] || limObj['limit-uptime']);
                }
            }
        }

        const profilesRes = await fetchAPI('user-manager/profile');
        const profiles = profilesRes.ok ? profilesRes.data : null;
        const profObj = profiles && Array.isArray(profiles)
            ? profiles.find(p => (p.name || '').trim() === profileName)
            : null;

        if (profObj && profObj.validity) {
            validitySec = parseSec(profObj.validity);
        }

        const monitorRes = await fetchAPI("user-manager/user/monitor", "POST", { numbers: umUser[".id"], once: "" });
        const monitorData = monitorRes.ok ? monitorRes.data : null;
        let item = Array.isArray(monitorData) ? monitorData[0] : monitorData;

        if (!item || (!item["total-download"] && !item["download"])) {
            const monitorAltRes = await fetchAPI("user-manager/user/monitor", "POST", { numbers: cleanCard, once: "" });
            const monitorAlt = monitorAltRes.ok ? monitorAltRes.data : null;
            item = Array.isArray(monitorAlt) ? monitorAlt[0] : monitorAlt;
        }

        let totalBytesUsed = 0n;
        let uptimeUsedStr = "0s";

        if (item) {
            const downB = BigInt(item["total-download"] || item["download"] || 0);
            const downGw = BigInt(item["total-download-gigawords"] || item["download-gigawords"] || 0);
            const upB = BigInt(item["total-upload"] || item["upload"] || 0);
            const upGw = BigInt(item["total-upload-gigawords"] || item["upload-gigawords"] || 0);
            totalBytesUsed = ((downGw + upGw) * 4294967296n) + downB + upB;
            uptimeUsedStr = item["total-uptime"] || item["uptime"] || "0s";
        }

        const dRem = limitBytesTotal > totalBytesUsed ? (limitBytesTotal - totalBytesUsed) : 0n;
        const timeUsedSec = parseSec(uptimeUsedStr);
        const tRemSec = Math.max(0, uptimeLimitSec - timeUsedSec);

        const activesRes = await fetchAPI('ip/hotspot/active');
        const actives = activesRes.ok ? activesRes.data : null;
        const active = actives && Array.isArray(actives)
            ? actives.find(a => (a.user || '').trim() === cleanCard)
            : null;

        let aSt = "❌ غير متصل";
        let liveIP = "0.0.0.0";
        let liveMAC = "00:00:00:00:00:00";
        let sessTimeRaw = "0s";
        let sessSize = "0 بايت";
        let subSpd = "غير متصل";

        let rxStr = "0 كيلو بايت";
        let txStr = "0 كيلو بايت";

        if (active) {
            aSt = "✅ متصل الآن";
            liveIP = active.address || "0.0.0.0";
            liveMAC = active['mac-address'] || "00:00:00:00:00:00";
            sessTimeRaw = active.uptime || "0s";

            const sBytes = BigInt(parseInt(active['bytes-in'] || 0, 10) + parseInt(active['bytes-out'] || 0, 10));
            sessSize = formatSize(sBytes);

            const dom = active.domain || '';
            if (dom) {
                if (typeof dom === 'string' && dom.includes('M')) {
                    subSpd = `${dom.split('M')[0]} ميجا بايت`;
                } else {
                    subSpd = dom.name || dom;
                }
            }

            const queuesRes = await fetchAPI('queue/simple');
            const queues = queuesRes.ok ? queuesRes.data : null;
            const matchedQueue = queues && Array.isArray(queues)
                ? queues.find(q => (q.target || '').includes(liveIP) || (q.name || '').includes(cleanCard))
                : null;

            let rBits = 0;
            let tBits = 0;

            if (matchedQueue && matchedQueue.rate) {
                const partsRate = String(matchedQueue.rate).split('/');
                if (partsRate.length === 2) {
                    tBits = parseInt(partsRate[0], 10) || 0;
                    rBits = parseInt(partsRate[1], 10) || 0;
                }
            }

            if (rBits === 0 && tBits === 0) {
                const hotspotServersRes = await fetchAPI('ip/hotspot');
                const hotspotServers = hotspotServersRes.ok ? hotspotServersRes.data : null;
                const serverObj = hotspotServers && Array.isArray(hotspotServers)
                    ? hotspotServers.find(s => s.name === active.server)
                    : null;
                const interfaceName = serverObj ? serverObj.interface : null;

                if (interfaceName) {
                    const monitorIfaceRes = await fetchAPI(`interface/monitor?numbers=${encodeURIComponent(interfaceName)}&once=true`);
                    const monitorIface = monitorIfaceRes.ok ? monitorIfaceRes.data : null;
                    if (monitorIface && Array.isArray(monitorIface) && monitorIface.length > 0) {
                        rBits = parseInt(monitorIface[0]['rx-bits-per-second'] || 0, 10);
                        tBits = parseInt(monitorIface[0]['tx-bits-per-second'] || 0, 10);
                    }
                }
            }

            if (rBits === 0 && tBits === 0) {
                const allIftrsRes = await fetchAPI('interface');
                const allIftrs = allIftrsRes.ok ? allIftrsRes.data : null;
                if (allIftrs && Array.isArray(allIftrs)) {
                    for (const inf of allIftrs) {
                        const mRes = await fetchAPI(`interface/monitor?numbers=${encodeURIComponent(inf.name)}&once=true`);
                        const mData = mRes.ok ? mRes.data : null;
                        if (mData && Array.isArray(mData) && mData.length > 0) {
                            const cRx = parseInt(mData[0]['rx-bits-per-second'] || 0, 10);
                            const cTx = parseInt(mData[0]['tx-bits-per-second'] || 0, 10);
                            if (cRx > 0 || cTx > 0) {
                                rBits = cRx;
                                tBits = cTx;
                                break;
                            }
                        }
                    }
                }
            }

            if (rBits >= 1000000) {
                rxStr = `${(rBits / 1000000).toFixed(2)} ميجا بايت`;
            } else if (rBits > 0) {
                rxStr = `${Math.round(rBits / 1000)} كيلو بايت`;
            }

            if (tBits >= 1000000) {
                txStr = `${(tBits / 1000000).toFixed(2)} ميجا بايت`;
            } else if (tBits > 0) {
                txStr = `${Math.round(tBits / 1000)} كيلو بايت`;
            }
        }

        const currSpd = `تحميل: ${rxStr} - رفع: ${txStr}`;

        let validityRemainingSec = validitySec;
        let validityUsedSec = 0;
        let endDateFormatted = 'غير مفعل';

        if (upRec && upRec['end-time']) {
            const rawEnd = upRec['end-time'];
            try {
                const endDate = new Date(rawEnd);
                const nowDate = new Date();
                if (!isNaN(endDate.getTime())) {
                    const diffMs = endDate.getTime() - nowDate.getTime();
                    validityRemainingSec = diffMs > 0 ? Math.floor(diffMs / 1000) : 0;
                    if (validityRemainingSec > validitySec) validityRemainingSec = validitySec;
                    validityUsedSec = Math.max(0, validitySec - validityRemainingSec);
                    endDateFormatted = formatEndTime(rawEnd);
                } else {
                    endDateFormatted = rawEnd;
                }
            } catch (e) {
                endDateFormatted = rawEnd;
            }
        }

        const timeRemainingText = formatTime(tRemSec);
        const sizeRemainingText = formatSize(dRem);

        const now = new Date();
        const timeShow = now.toLocaleTimeString('ar-YE', { hour: '2-digit', minute: '2-digit' });
        const dateShow = now.toLocaleDateString('ar-YE', { year: 'numeric', month: 'long', day: 'numeric' });
        const dateTimeFinal = `${timeShow} | ${dateShow}`;
        const priceStr = `${profileName} ريال يمني`;

        let msg = `🌐 عزيزنا المشترك المتميز..\nيسعدنا ويشرفنا انضمامك لـ شبكة قويره نت.\n\n`;
        msg += `📱 تفاصيل الكرت الرئيسية:\n`;
        msg += `🔹 رقم الكرت: ${cleanCard}\n`;
        msg += `💰 سعر الكرت: ${priceStr}\n`;
        msg += `👥 عدد المستخدمين: ${sharedUsers} أشخاص\n`;
        msg += `🚀 سرعة الاشتراك: ${subSpd}\n`;
        msg += `🕐 وقت الكرت: ${formatTime(uptimeLimitSec)}\n`;
        msg += `💾 حجم الكرت: ${limitBytesTotal > 0n ? formatSize(limitBytesTotal) : 'مفتوح'}\n`;
        msg += `✅ صلاحية الكرت: ${formatTime(validitySec)}\n\n`;

        msg += `📈 بيانات المستخدم:\n`;
        msg += `🕖 الوقت المستخدم: ${formatTime(timeUsedSec)}\n`;
        msg += `📋 الحجم المستخدم: ${formatSize(totalBytesUsed)}\n`;
        msg += `⏳ الصلاحية المستخدمة: ${formatTime(validityUsedSec)}\n\n`;

        msg += `🔍 بيانات المتبقي:\n`;
        msg += `🕒 الوقت المتبقي: ${timeRemainingText}\n`;
        msg += `📆 الحجم المتبقي: ${sizeRemainingText}\n`;
        msg += `⏳ الصلاحية المتبقية: ${formatTime(validityRemainingSec)}\n`;
        msg += `🎏 تاريخ الانتهاء: ${endDateFormatted}\n\n`;

        msg += `💻 بيانات الجلسة المتميزة:\n`;
        msg += `🕛 وقت الجلسة: ${formatTime(parseSec(sessTimeRaw))}\n`;
        msg += `📇 حجم الجلسة: ${sessSize}\n`;
        msg += `🌐 الآيبي: ${liveIP}\n`;
        msg += `🔗 الماك: ${liveMAC}\n`;
        msg += `🚩 الحالة: ${aSt}\n`;
        msg += `🚀 سرعة اللحظة: ${currSpd}\n\n`;
        msg += `🕕 توقيت الاستعلام: ${dateTimeFinal}\n\n`;
        msg += `🏃 رحلة ممتعة مع قويره نت!`;

        return { status: 'ok', message: msg };
    } catch (err) {
        console.error("❌ خطأ أثناء معالجة الكرت من الميكروتك:", err);
        return { status: 'unreachable' };
    }
}

async function startBot() {
    isReconnecting = false;
    const { state, saveCreds } = await useMultiFileAuthState('auth_info_baileys');
    const sock = makeWASocket({
        auth: state,
        logger: pino({ level: 'silent' }),
        browser: ['QwairahBridge', 'Chrome', '1.0.0'],
        markOnlineOnConnect: false
    });

    if (!sock.authState.creds.registered) {
        await delay(1500);
        const phoneNumber = WA_PAIRING_PHONE.replace(/[^0-9]/g, '');
        const code = await sock.requestPairingCode(phoneNumber);
        console.log(`\n========================================`);
        console.log(`🔑 رمز الربط الخاص بك هو: ${code?.match(/.{1,4}/g)?.join('-') || code}`);
        console.log(`========================================\n`);
    }

    sock.ev.on('creds.update', saveCreds);

    sock.ev.on('connection.update', async (update) => {
        const { connection, lastDisconnect } = update;
        if (connection === 'open') {
            console.log("✅ البوت المدمج متصل بنجاح بواتساب وجاهز للاستعلام ورصد الإيداعات!");
            if (!pollingStarted) {
                pollingStarted = true;
                pollChannelReplies(sock);
            }
        } else if (connection === 'close') {
            const statusCode = lastDisconnect?.error?.output?.statusCode;
            if (statusCode !== DisconnectReason.loggedOut && !isReconnecting) {
                isReconnecting = true;
                await delay(3000);
                startBot();
            }
        }
    });

    sock.ev.on('messages.upsert', async ({ messages, type }) => {
        if (type !== 'notify') return;
        const m = messages.at(0);
        if (!m || !m.message) return;

        const senderID = m.key.remoteJid;
        if (!senderID || senderID === 'status@broadcast') return;

        const fullText = extractMessageText(m);
        if (!fullText) return;

        // 1) رصد رسائل الإيداع التي تحتوي على (تم إيداع مبلغ) من أي مصدر في واتساب
        const deposit = parseKuraimiDeposit(fullText);
        if (deposit) {
            const dedupKey = `${deposit.refNumber}/${deposit.amount}`;
            const prevTime = sentKuraimiRefs.get(dedupKey);
            if (!prevTime || Date.now() - prevTime >= 60000) {
                sentKuraimiRefs.set(dedupKey, Date.now());
                console.log(`🏦 تم رصد إيداع: [${deposit.formatted}] من (${senderID})`);
                const depRes = await sendDepositToChannel(deposit.formatted);
                if (depRes && depRes.ok) {
                    console.log(`📤 تم إرسال [${deposit.formatted}] إلى القناة (${KURAIMI_CHANNEL_ID}) بنجاح.`);
                } else {
                    console.error(`❌ فشل إرسال [${deposit.formatted}] إلى القناة (${KURAIMI_CHANNEL_ID}):`, depRes);
                }
            }
        }

        // 2) استعلام الكروت من الرسائل الخاصة الواردة من العملاء
        if (m.key.fromMe || senderID.endsWith('@g.us')) return;
        if (!/^\d{6,15}$/.test(fullText)) return;

        const existingReq = pendingRequests.get(fullText);
        if (existingReq && Date.now() - existingReq.createdAt < 10000) {
            return;
        }

        console.log(`📩 استعلام عن الكرت [${fullText}] من الرقم: ${senderID}`);

        const currentReqContext = {
            waSender: senderID,
            sourceMsg: m,
            createdAt: Date.now()
        };

        await reactToCustomerMsg(sock, currentReqContext, '🔎');

        const mkResult = await queryMikrotik(fullText);
        if (mkResult.status === 'ok') {
            await replyToCustomerMsg(sock, currentReqContext, mkResult.message);
            await reactToCustomerMsg(sock, currentReqContext, '✅');
            return;
        }

        try {
            await replyToCustomerMsg(sock, currentReqContext, WAITING_MESSAGE);
        } catch (waitErr) {
            console.error("⚠️ تعذر إرسال رسالة الانتظار للعميل:", waitErr?.message || waitErr);
        }

        if (existingReq && existingReq.timer) {
            clearTimeout(existingReq.timer);
        }

        const timer = setTimeout(async () => {
            const current = pendingRequests.get(fullText);
            if (!current) return;
            pendingRequests.delete(fullText);

            console.log(`⏳ انتهت مهلة ${WAIT_TIMEOUT_MS / 1000} ثانية دون رد من القناة للكرت [${fullText}]، إرسال تنبيه خارج الشبكة...`);
            try {
                await replyToCustomerMsg(sock, current, getOutOfNetworkMessage());
                await reactToCustomerMsg(sock, current, '⚠️');
            } catch (e) {
                console.error("❌ فشل إرسال رسالة التنبيه للعميل:", e?.message || e);
            }
        }, WAIT_TIMEOUT_MS);

        pendingRequests.set(fullText, {
            waSender: senderID,
            sourceMsg: m,
            timer,
            createdAt: Date.now()
        });

        const tgRes = await sendToChannel(fullText);
        if (!tgRes || !tgRes.ok) {
            console.error("❌ فشل إرسال الكرت للقناة:", tgRes);
            clearTimeout(timer);
            pendingRequests.delete(fullText);
            try {
                await replyToCustomerMsg(sock, currentReqContext, getOutOfNetworkMessage());
                await reactToCustomerMsg(sock, currentReqContext, '⚠️');
            } catch (sendErr) {
                console.error("❌ فشل إرسال رسالة التنبيه بعد فشل القناة:", sendErr?.message || sendErr);
            }
        } else {
            console.log(`📨 تم إرسال الكرت [${fullText}] إلى القناة (${CHANNEL_CHAT_ID}) بنجاح، انتظار الرد لمدة دقيقة...`);
        }
    });
}

process.on('uncaughtException', (err) => {
    console.error('💥 خطأ غير متوقع (uncaughtException):', err?.message || err);
});

process.on('unhandledRejection', (reason) => {
    console.error('💥 وعد مرفوض بدون معالجة (unhandledRejection):', reason);
});

startBot();
EOF

pm2 delete kuraimi-channel 2>/dev/null || true
pm2 flush
node -c ~/whatsapp-telegram.js && (pm2 restart whatsapp-telegram --update-env || pm2 start ~/whatsapp-telegram.js --name "whatsapp-telegram")
pm2 save
sleep 3
pm2 status
pm2 logs whatsapp-telegram --lines 20 --nostream
