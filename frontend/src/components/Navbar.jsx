import React from 'react';
import { Link, useNavigate, useLocation } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

export default function Navbar() {
  const { user, logout } = useAuth();
  const navigate  = useNavigate();
  const location  = useLocation();

  const handleLogout = async () => { await logout(); navigate('/login'); };
  const active = (path) => location.pathname === path ? { color: '#6c63ff' } : {};

  return (
    <nav style={{
      background: '#1a1d27',
      borderBottom: '1px solid #2a2d3e',
      padding: '0 24px',
      height: 56,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      position: 'sticky',
      top: 0,
      zIndex: 100
    }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 24 }}>
        <Link to="/" style={{ fontWeight: 700, fontSize: 17, color: '#e2e8f0' }}>
          &lt;/&gt; CodeKerdos
        </Link>
        {user && (
          <>
            <Link to="/products" style={{ color: '#94a3b8', fontSize: 14, ...active('/products') }}>Courses</Link>
            <Link to="/orders"   style={{ color: '#94a3b8', fontSize: 14, ...active('/orders')   }}>My Enrollments</Link>
            {user.role === 'admin' && (
              <Link to="/admin" style={{ color: '#94a3b8', fontSize: 14, ...active('/admin') }}>Admin</Link>
            )}
          </>
        )}
      </div>

      <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
        {user ? (
          <>
            <span style={{ color: '#94a3b8', fontSize: 13 }}>
              {user.email}
              <span style={{
                marginLeft: 8, background: 'rgba(108,99,255,.2)', color: '#6c63ff',
                borderRadius: 99, padding: '1px 8px', fontSize: 11, fontWeight: 600
              }}>{user.role}</span>
            </span>
            <button className="btn-outline" style={{ padding: '6px 14px', fontSize: 13 }} onClick={handleLogout}>
              Logout
            </button>
          </>
        ) : (
          <>
            <Link to="/login"><button className="btn-outline" style={{ padding: '6px 14px', fontSize: 13 }}>Login</button></Link>
            <Link to="/register"><button className="btn-primary" style={{ padding: '6px 14px', fontSize: 13 }}>Register</button></Link>
          </>
        )}
      </div>
    </nav>
  );
}
