import React, { useState, useEffect, useCallback } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api/axios';

function ProductCard({ product, onOrder }) {
  const stars = '★'.repeat(Math.round(product.avgRating || 0)) + '☆'.repeat(5 - Math.round(product.avgRating || 0));
  return (
    <div className="card" style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start' }}>
        <span className={`badge ${product.category === 'course' ? 'badge-purple' : 'badge-green'}`}>
          {product.category}
        </span>
        <span style={{ fontWeight: 700, color: '#6c63ff', fontSize: 16 }}>${product.price}</span>
      </div>
      <div>
        <h3 style={{ fontSize: 15, fontWeight: 600, marginBottom: 4, lineHeight: 1.3 }}>{product.title}</h3>
        <p className="text-muted" style={{ fontSize: 13, lineHeight: 1.5, display: '-webkit-box', WebkitLineClamp: 2, WebkitBoxOrient: 'vertical', overflow: 'hidden' }}>
          {product.description}
        </p>
      </div>
      {product.tags?.length > 0 && (
        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
          {product.tags.slice(0,3).map(t => (
            <span key={t} style={{ fontSize: 11, background: '#2a2d3e', padding: '2px 8px', borderRadius: 99, color: '#94a3b8' }}>{t}</span>
          ))}
        </div>
      )}
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 'auto' }}>
        <span style={{ color: '#f59e0b', fontSize: 13 }}>{stars} <span className="text-muted">({product.reviews?.length || 0})</span></span>
        <button className="btn-primary" style={{ padding: '6px 16px', fontSize: 13 }} onClick={() => onOrder(product)}>
          Enroll
        </button>
      </div>
    </div>
  );
}

export default function ProductsPage() {
  const navigate = useNavigate();
  const [products, setProducts]   = useState([]);
  const [recs, setRecs]           = useState([]);
  const [loading, setLoading]     = useState(true);
  const [search, setSearch]       = useState('');
  const [category, setCategory]   = useState('');
  const [page, setPage]           = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [ordering, setOrdering]   = useState(null);
  const [msg, setMsg]             = useState('');

  const fetchProducts = useCallback(async () => {
    setLoading(true);
    try {
      const params = { page, limit: 9 };
      if (search)   params.search   = search;
      if (category) params.category = category;
      const { data } = await api.get('/api/products', { params });
      setProducts(data.data.products);
      setTotalPages(data.data.totalPages);
    } catch {}
    setLoading(false);
  }, [page, search, category]);

  useEffect(() => { fetchProducts(); }, [fetchProducts]);

  useEffect(() => {
    api.get('/api/recommendations').then(r => setRecs(r.data.data?.recommendations || [])).catch(() => {});
  }, []);

  const handleOrder = async (product) => {
    setOrdering(product._id);
    setMsg('');
    try {
      await api.post('/api/orders', {
        items: [{ productId: product._id, productTitle: product.title, quantity: 1, unitPrice: product.price }]
      });
      setMsg(`✅ Enrolled in "${product.title}"!`);
    } catch (err) {
      setMsg(`❌ ${err.response?.data?.message || 'Enrollment failed'}`);
    } finally {
      setOrdering(null);
    }
  };

  return (
    <div className="container" style={{ padding: '32px 24px' }}>
      <h1 className="page-title">Courses &amp; Resources</h1>

      {/* Filters */}
      <div style={{ display: 'flex', gap: 12, marginBottom: 24, flexWrap: 'wrap' }}>
        <input style={{ maxWidth: 280 }} placeholder="Search…" value={search}
          onChange={e => { setSearch(e.target.value); setPage(1); }} />
        <select style={{ maxWidth: 160 }} value={category}
          onChange={e => { setCategory(e.target.value); setPage(1); }}>
          <option value="">All categories</option>
          {['course','book','software','hardware','other'].map(c => <option key={c} value={c}>{c}</option>)}
        </select>
        {(search || category) && (
          <button className="btn-outline" onClick={() => { setSearch(''); setCategory(''); setPage(1); }}>Clear</button>
        )}
      </div>

      {msg && <p style={{ marginBottom: 16, color: msg.startsWith('✅') ? '#22c55e' : '#ef4444' }}>{msg}</p>}

      {/* Product grid */}
      {loading ? <div className="spinner"/> : (
        <>
          {products.length === 0
            ? <p className="text-muted">No courses found.</p>
            : <div className="grid-3">{products.map(p => (
                <ProductCard key={p._id} product={p} onOrder={handleOrder} />
              ))}</div>
          }

          {/* Pagination */}
          {totalPages > 1 && (
            <div style={{ display: 'flex', gap: 8, justifyContent: 'center', marginTop: 32 }}>
              <button className="btn-outline" disabled={page === 1} onClick={() => setPage(p => p-1)}>← Prev</button>
              <span style={{ display: 'flex', alignItems: 'center', padding: '0 12px', color: '#94a3b8', fontSize: 13 }}>
                Page {page} / {totalPages}
              </span>
              <button className="btn-outline" disabled={page === totalPages} onClick={() => setPage(p => p+1)}>Next →</button>
            </div>
          )}
        </>
      )}

      {/* Recommendations */}
      {recs.length > 0 && (
        <div style={{ marginTop: 48 }}>
          <h2 style={{ fontSize: 18, fontWeight: 700, marginBottom: 16 }}>✨ Recommended for You</h2>
          <div style={{ display: 'flex', gap: 10, overflowX: 'auto', paddingBottom: 8 }}>
            {recs.slice(0,6).map(r => (
              <div key={r.productId} style={{
                minWidth: 160, background: '#1a1d27', border: '1px solid #2a2d3e',
                borderRadius: 8, padding: 14, flexShrink: 0
              }}>
                <p style={{ fontSize: 12, color: '#94a3b8', marginBottom: 4 }}>{r.reason}</p>
                <p style={{ fontSize: 13, fontWeight: 500, wordBreak: 'break-all' }}>{r.productId.slice(-8)}</p>
                <p style={{ fontSize: 11, color: '#6c63ff', marginTop: 4 }}>score: {r.score}</p>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
