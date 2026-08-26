import React from 'react'
import { Routes, Route } from 'react-router-dom'
import { AuthProvider } from './context/AuthContext'
import { Navbar } from './components/Navbar'
import { ProtectedRoute } from './components/ProtectedRoute'

import { Login } from './pages/Login'
import { Register } from './pages/Register'
import { Dashboard } from './pages/Dashboard'
import { Classes } from './pages/Classes'
import { ClassDetail } from './pages/ClassDetail'
import { Materials } from './pages/Materials'
import { Games } from './pages/Games'
import { Assignments } from './pages/Assignments'
import { Analytics } from './pages/Analytics'
import { AdminUsers } from './pages/AdminUsers'

export function App() {
  return (
    <AuthProvider>
      <div className="min-h-screen bg-slate-50 flex flex-col justify-between selection:bg-brand-500 selection:text-white">
        <div>
          <Navbar />
          <main>
            <Routes>
              <Route path="/" element={<Dashboard />} />
              <Route path="/login" element={<Login />} />
              <Route path="/register" element={<Register />} />
              
              <Route
                path="/classes"
                element={
                  <ProtectedRoute>
                    <Classes />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/classes/:classId"
                element={
                  <ProtectedRoute>
                    <ClassDetail />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/materials"
                element={
                  <ProtectedRoute>
                    <Materials />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/games"
                element={
                  <ProtectedRoute>
                    <Games />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/assignments"
                element={
                  <ProtectedRoute>
                    <Assignments />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/analytics"
                element={
                  <ProtectedRoute>
                    <Analytics />
                  </ProtectedRoute>
                }
              />
              <Route
                path="/admin"
                element={
                  <ProtectedRoute allowedRoles={['admin']}>
                    <AdminUsers />
                  </ProtectedRoute>
                }
              />
            </Routes>
          </main>
        </div>

        {/* Global Footer */}
        <footer className="bg-white border-t border-slate-200 mt-12 py-6">
          <div className="max-w-7xl mx-auto px-4 text-center text-xs text-slate-500">
            <p className="font-bold text-slate-700">LỚP HỌC VUI © 2026 - EdTech Management & Interactive Learning Platform</p>
            <p className="mt-1 text-[11px] text-slate-400">Powered by React (Vite) + Tailwind CSS + Supabase (Auth, RLS, Storage)</p>
          </div>
        </footer>
      </div>
    </AuthProvider>
  )
}

export default App
