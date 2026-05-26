const nodemailer = require('nodemailer');
const logger     = require('../config/logger');

let transporter;

async function createTransporter() {
  if (process.env.SMTP_USER && process.env.SMTP_PASS) {
    transporter = nodemailer.createTransport({
      host: process.env.SMTP_HOST,
      port: parseInt(process.env.SMTP_PORT),
      secure: false,
      auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS }
    });
    logger.info('Email transporter configured (SMTP)');
  } else {
    // Auto-create Ethereal test account for local dev
    const testAccount = await nodemailer.createTestAccount();
    transporter = nodemailer.createTransport({
      host: 'smtp.ethereal.email',
      port: 587,
      secure: false,
      auth: { user: testAccount.user, pass: testAccount.pass }
    });
    logger.info('Email transporter configured (Ethereal test)', {
      user: testAccount.user,
      previewUrl: 'https://ethereal.email'
    });
  }
}

async function sendEmail({ to, subject, html, text }) {
  if (!transporter) {
    logger.warn('Email transporter not ready — simulating only');
    logger.info('[EMAIL SIM]', { to, subject, text });
    return;
  }
  try {
    const info = await transporter.sendMail({
      from: process.env.EMAIL_FROM || '"CodeKerdos" <noreply@codekerdos.dev>',
      to,
      subject,
      text,
      html
    });
    logger.info('Email sent', {
      to,
      subject,
      messageId: info.messageId,
      previewUrl: nodemailer.getTestMessageUrl(info) || null
    });
  } catch (err) {
    logger.error('Email send failed', { to, subject, error: err.message });
  }
}

// ── Email templates ────────────────────────────────────────────────
function welcomeTemplate(firstName) {
  return {
    subject: 'Welcome to CodeKerdos!',
    html: `<h1>Welcome${firstName ? ', ' + firstName : ''}!</h1>
           <p>Your CodeKerdos account has been created. Start learning DevOps &amp; Cloud today.</p>
           <p>Happy coding!</p>`,
    text: `Welcome${firstName ? ', ' + firstName : ''} to CodeKerdos! Your account has been created.`
  };
}

function orderConfirmTemplate(order) {
  const itemsList = (order.items || [])
    .map(i => `<li>${i.productTitle} x${i.quantity} — $${i.totalPrice}</li>`)
    .join('');
  return {
    subject: `Order Confirmed #${order.orderId}`,
    html: `<h2>Order Confirmed!</h2>
           <p>Your order <strong>#${order.orderId}</strong> has been placed.</p>
           <ul>${itemsList}</ul>
           <p><strong>Total: $${order.totalAmount}</strong></p>`,
    text: `Order #${order.orderId} confirmed. Total: $${order.totalAmount}`
  };
}

function orderCancelledTemplate(order) {
  return {
    subject: `Order Cancelled #${order.orderId}`,
    html: `<h2>Order Cancelled</h2>
           <p>Your order <strong>#${order.orderId}</strong> has been cancelled.</p>
           <p>Refund of $${order.totalAmount} will be processed within 5-7 business days.</p>`,
    text: `Order #${order.orderId} cancelled. Refund of $${order.totalAmount} incoming.`
  };
}

module.exports = { createTransporter, sendEmail, welcomeTemplate, orderConfirmTemplate, orderCancelledTemplate };
