import React, { useState, useEffect } from 'react';
import api from '../api/axios';

const STATUS_COLORS = {
  pending:    'badge-purple',
  confirmed:  'badge-green',
  completed:  'badge-green',
  cancelled:  'badge-red',
  refunded:   'badge-red',
  processing: 'badge-purple'
};

export default function OrdersPage() {
  const [orders, setOrders]   = useState([]);
  const [loading, setLoading] = useState(true);
  const [cancelling, setCancelling] = useState(null);
  const [msg, setMsg]         = useState('');

  const fetchOrders = async () => {
    setLoading(true);
    try {
      const { data } = await api.get('/api/orders');
      setOrders(data.data.orders);
    } catch {}
    setLoading(false);
  };

  useEffect(() => { fetchOrders(); }, []);

  const handleCancel = async (orderId) => {
    setCancelling(orderId);
    setMsg('');
    try {
      await api.patch(`/api/orders/${orderId}/cancel`);
      setMsg('✅ Order cancelled');
      fetchOrders();
    } catch (err) {
      setMsg(`❌ ${err.response?.data?.message || 'Cancel failed'}`);
    } finally {
      setCancelling(null);
    }
  };

  return (
    <div className="container" style={{ padding: '32px 24px' }}>
      <h1 className="page-title">My Enrollments</h1>
      {msg && <p style={{ marginBottom: 16, color: msg.startsWith('✅') ? '#22c55e' : '#ef4444' }}>{msg}</p>}

      {loading ? <div className="spinner"/> : orders.length === 0 ? (
        <p className="text-muted">You haven't enrolled in anything yet.</p>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          {orders.map(order => (
            <div key={order.id} className="card">
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 12 }}>
                <div>
                  <span style={{ fontFamily: 'monospace', fontSize: 13, color: '#94a3b8' }}>#{order.id.slice(-8)}</span>
                  <span className={`badge ${STATUS_COLORS[order.status] || 'badge-purple'}`} style={{ marginLeft: 10 }}>
                    {order.status}
                  </span>
                </div>
                <span style={{ fontWeight: 700, color: '#6c63ff' }}>${order.totalAmount}</span>
              </div>

              {order.items?.length > 0 && (
                <div style={{ marginBottom: 12 }}>
                  {order.items.map(item => (
                    <div key={item.id} style={{ display: 'flex', justifyContent: 'space-between', padding: '6px 0', borderBottom: '1px solid #2a2d3e', fontSize: 14 }}>
                      <span>{item.productTitle} <span className="text-muted">×{item.quantity}</span></span>
                      <span style={{ color: '#94a3b8' }}>${item.totalPrice}</span>
                    </div>
                  ))}
                </div>
              )}

              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span className="text-muted">{new Date(order.createdAt).toLocaleString()}</span>
                {['pending','confirmed','processing'].includes(order.status) && (
                  <button
                    className="btn-danger"
                    style={{ padding: '5px 14px', fontSize: 13 }}
                    disabled={cancelling === order.id}
                    onClick={() => handleCancel(order.id)}
                  >
                    {cancelling === order.id ? 'Cancelling…' : 'Cancel'}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
