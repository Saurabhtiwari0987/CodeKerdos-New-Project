import React from 'react';
import { Link } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

const FEATURES = [
  { icon: '🔐', title: 'Auth Service',           desc: 'JWT login, register, RBAC, refresh tokens' },
  { icon: '👤', title: 'User Service',            desc: 'Profile management with PostgreSQL' },
  { icon: '📦', title: 'Course Service',           desc: 'CRUD with MongoDB + Redis caching' },
  { icon: '🛒', title: 'Enrollment Service',      desc: 'Enrollments with Kafka event publishing' },
  { icon: '🔔', title: 'Notification Service',    desc: 'Kafka consumer + email simulation' },
  { icon: '🤖', title: 'Recommendation Service',  desc: 'Collaborative + content-based filtering' },
  { icon: '🚪', title: 'API Gateway',             desc: 'Proxy, JWT validation, rate limiting' },
];

const STACK = [
  ['Node.js', '#68a063'], ['Express', '#fff'], ['PostgreSQL', '#336791'],
  ['MongoDB', '#47a248'], ['Redis', '#d82c20'], ['Kafka', '#231f20'],
  ['Docker', '#2496ed'], ['Kubernetes', '#326ce5'], ['Terraform', '#7b42bc'],
];

export default function HomePage() {
  const { user } = useAuth();
  return (
    <div className="container" style={{ padding: '48px 24px' }}>
      {/* Hero */}
      <div style={{ textAlign: 'center', marginBottom: 56 }}>
        <h1 style={{ fontSize: 36, fontWeight: 800, lineHeight: 1.2, marginBottom: 14 }}>
          Learn. Build. Deploy.<br/>
          <span style={{ color: '#6c63ff' }}>CodeKerdos</span>
        </h1>
        <p className="text-muted" style={{ fontSize: 16, maxWidth: 520, margin: '0 auto 28px' }}>
          Production-grade DevOps &amp; Cloud courses · Kafka · Redis · PostgreSQL · MongoDB · Docker · Kubernetes · AWS
        </p>
        {user ? (
          <Link to="/products">
            <button className="btn-primary" style={{ padding: '11px 28px', fontSize: 15 }}>Browse Courses →</button>
          </Link>
        ) : (
          <div style={{ display: 'flex', gap: 12, justifyContent: 'center' }}>
            <Link to="/register"><button className="btn-primary" style={{ padding: '11px 28px', fontSize: 15 }}>Get Started</button></Link>
            <Link to="/login"><button className="btn-outline" style={{ padding: '11px 28px', fontSize: 15 }}>Sign In</button></Link>
          </div>
        )}
      </div>

      {/* Services grid */}
      <h2 style={{ fontSize: 18, fontWeight: 700, marginBottom: 20 }}>Platform Architecture</h2>
      <div className="grid-2" style={{ marginBottom: 48 }}>
        {FEATURES.map(f => (
          <div key={f.title} className="card" style={{ display: 'flex', gap: 14, alignItems: 'flex-start' }}>
            <span style={{ fontSize: 26 }}>{f.icon}</span>
            <div>
              <p style={{ fontWeight: 600, marginBottom: 4 }}>{f.title}</p>
              <p className="text-muted" style={{ fontSize: 13 }}>{f.desc}</p>
            </div>
          </div>
        ))}
      </div>

      {/* Stack */}
      <h2 style={{ fontSize: 18, fontWeight: 700, marginBottom: 16 }}>Tech Stack</h2>
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 10 }}>
        {STACK.map(([name, color]) => (
          <span key={name} style={{
            background: '#1a1d27', border: '1px solid #2a2d3e',
            borderRadius: 99, padding: '5px 16px',
            fontSize: 13, fontWeight: 600, color
          }}>{name}</span>
        ))}
      </div>
    </div>
  );
}
