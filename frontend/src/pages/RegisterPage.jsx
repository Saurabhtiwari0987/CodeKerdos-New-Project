import React, { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

export default function RegisterPage() {
  const { register }  = useAuth();
  const navigate      = useNavigate();
  const [form, setForm]   = useState({ email: '', password: '', firstName: '', lastName: '', role: 'user' });
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);
    try {
      await register(form);
      navigate('/products');
    } catch (err) {
      const errs = err.response?.data?.errors;
      setError(errs ? errs.join(', ') : (err.response?.data?.message || 'Registration failed'));
    } finally {
      setLoading(false);
    }
  };

  const field = (key, label, type = 'text', placeholder = '') => (
    <div style={{ marginBottom: 14 }}>
      <label className="text-muted" style={{ display: 'block', marginBottom: 6 }}>{label}</label>
      <input
        type={type} value={form[key]} placeholder={placeholder}
        onChange={e => setForm(f => ({ ...f, [key]: e.target.value }))}
        required={['email','password'].includes(key)}
      />
    </div>
  );

  return (
    <div className="flex-center" style={{ minHeight: '80vh', padding: '24px 0' }}>
      <div className="card" style={{ width: '100%', maxWidth: 420 }}>
        <h2 style={{ marginBottom: 24, fontSize: 20, fontWeight: 700 }}>Join CodeKerdos</h2>
        <form onSubmit={handleSubmit}>
          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10, marginBottom: 0 }}>
            {field('firstName', 'First Name', 'text', 'Jane')}
            {field('lastName',  'Last Name',  'text', 'Doe')}
          </div>
          {field('email',    'Email',    'email',    'you@example.com')}
          {field('password', 'Password', 'password', 'Min 8 chars, upper + number')}
          <div style={{ marginBottom: 20 }}>
            <label className="text-muted" style={{ display: 'block', marginBottom: 6 }}>Account Type</label>
            <select value={form.role} onChange={e => setForm(f => ({ ...f, role: e.target.value }))}>
              <option value="user">User (learner / buyer)</option>
              <option value="instructor">Instructor</option>
            </select>
          </div>
          {error && <p className="text-error">{error}</p>}
          <button className="btn-primary" type="submit" disabled={loading} style={{ width: '100%', marginTop: 8 }}>
            {loading ? 'Creating account…' : 'Create Account'}
          </button>
        </form>
        <p className="text-muted" style={{ textAlign: 'center', marginTop: 16 }}>
          Already have an account? <Link to="/login">Sign in</Link>
        </p>
      </div>
    </div>
  );
}
