const { default: makeWASocket, DisconnectReason, useMultiFileAuthState } = require('@whiskeysockets/baileys');
const axios = require('axios');
const FormData = require('form-data');
const pino = require('pino');
const qrcode = require('qrcode-terminal');

const API_URL = process.env.API_URL || 'http://localhost:8000';
const ALLOWED_NUMBERS = (process.env.ALLOWED_NUMBERS || '').split(',').filter(Boolean);

// Store pending confirmations
const pendingTrades = new Map();

async function connectToWhatsApp() {
    const { state, saveCreds } = await useMultiFileAuthState('session');

    const sock = makeWASocket({
        auth: state,
        printQRInTerminal: false,
        logger: pino({ level: 'silent' })
    });

    sock.ev.on('connection.update', (update) => {
        const { connection, lastDisconnect, qr } = update;

        if (qr) {
            console.log('Scan this QR code to login:');
            qrcode.generate(qr, { small: true });
        }

        if (connection === 'close') {
            const shouldReconnect = lastDisconnect?.error?.output?.statusCode !== DisconnectReason.loggedOut;
            console.log('Connection closed. Reconnecting:', shouldReconnect);
            if (shouldReconnect) {
                connectToWhatsApp();
            }
        } else if (connection === 'open') {
            console.log('Connected to WhatsApp');
        }
    });

    sock.ev.on('creds.update', saveCreds);

    sock.ev.on('messages.upsert', async ({ messages }) => {
        for (const msg of messages) {
            if (msg.key.fromMe) continue;

            const sender = msg.key.remoteJid;
            const senderNumber = sender.split('@')[0];

            // Check if sender is allowed
            if (ALLOWED_NUMBERS.length > 0 && !ALLOWED_NUMBERS.includes(senderNumber)) {
                continue;
            }

            await handleMessage(sock, msg, sender);
        }
    });

    return sock;
}

async function handleMessage(sock, msg, sender) {
    // Check if it's an image
    if (msg.message?.imageMessage) {
        await handleImageMessage(sock, msg, sender);
        return;
    }

    // Check if it's a text reply for confirmation
    const text = msg.message?.conversation || msg.message?.extendedTextMessage?.text;
    if (text) {
        await handleTextMessage(sock, text.trim(), sender);
    }
}

async function handleImageMessage(sock, msg, sender) {
    try {
        await sock.sendMessage(sender, { text: 'Analyzing screenshot...' });

        // Download image
        const stream = await sock.downloadMediaMessage(msg);
        const chunks = [];
        for await (const chunk of stream) {
            chunks.push(chunk);
        }
        const buffer = Buffer.concat(chunks);

        // Upload to API
        const formData = new FormData();
        formData.append('file', buffer, { filename: 'screenshot.png', contentType: 'image/png' });

        const response = await axios.post(`${API_URL}/api/upload`, formData, {
            headers: formData.getHeaders()
        });

        const data = response.data;
        const p = data.parsed;

        // Store pending trade
        pendingTrades.set(sender, {
            tradeId: data.trade_id,
            parsed: p
        });

        // Send confirmation message
        const confirmMsg = `*Trade Parsed*

*${p.instrument}* ${p.direction === 'BUY' ? 'BUY' : 'SELL'}

Entry: ${p.entry_price}
Stop Loss: ${p.stop_loss} (${p.sl_pips} pips)
Take Profit: ${p.take_profit} (${p.tp_pips} pips)
Risk/Reward: 1:${p.risk_reward}
Lot Size: ${p.suggested_lot_size}

Reply:
*1* - Confirm & Execute Now
*2* - Confirm & Wait for Price
*3* - Change Lot Size
*4* - Cancel`;

        await sock.sendMessage(sender, { text: confirmMsg });

    } catch (error) {
        console.error('Error processing image:', error.message);
        await sock.sendMessage(sender, {
            text: 'Failed to parse screenshot. Please ensure SL, TP, and Entry are clearly visible.'
        });
    }
}

async function handleTextMessage(sock, text, sender) {
    const pending = pendingTrades.get(sender);

    if (!pending) {
        await sock.sendMessage(sender, {
            text: 'Send a TradingView screenshot to create a trade.'
        });
        return;
    }

    switch (text) {
        case '1':
            await confirmTrade(sock, sender, pending, 'immediate');
            break;
        case '2':
            await confirmTrade(sock, sender, pending, 'wait_for_price');
            break;
        case '3':
            await sock.sendMessage(sender, {
                text: 'Reply with the new lot size (e.g., 0.15):'
            });
            pending.awaitingLotSize = true;
            break;
        case '4':
            await cancelTrade(sock, sender, pending);
            break;
        default:
            if (pending.awaitingLotSize) {
                const newLot = parseFloat(text);
                if (!isNaN(newLot) && newLot >= 0.01) {
                    pending.parsed.suggested_lot_size = newLot;
                    pending.awaitingLotSize = false;
                    await sock.sendMessage(sender, {
                        text: `Lot size updated to ${newLot}\n\nReply *1* to Execute Now or *2* to Wait for Price`
                    });
                } else {
                    await sock.sendMessage(sender, {
                        text: 'Invalid lot size. Please enter a number >= 0.01'
                    });
                }
            }
            break;
    }
}

async function confirmTrade(sock, sender, pending, mode) {
    try {
        await axios.post(`${API_URL}/api/trades/${pending.tradeId}/confirm`, {
            lot_size: pending.parsed.suggested_lot_size,
            execution_mode: mode
        });

        pendingTrades.delete(sender);

        const modeText = mode === 'immediate' ? 'executing now' : 'waiting for price';
        await sock.sendMessage(sender, {
            text: `Trade confirmed and ${modeText}!\n\nYou'll be notified when executed.`
        });

    } catch (error) {
        console.error('Error confirming trade:', error.message);
        await sock.sendMessage(sender, {
            text: 'Failed to confirm trade. Please try again.'
        });
    }
}

async function cancelTrade(sock, sender, pending) {
    try {
        await axios.post(`${API_URL}/api/trades/${pending.tradeId}/cancel`);
        pendingTrades.delete(sender);
        await sock.sendMessage(sender, { text: 'Trade cancelled.' });
    } catch (error) {
        console.error('Error cancelling trade:', error.message);
    }
}

// Start
connectToWhatsApp().catch(console.error);
