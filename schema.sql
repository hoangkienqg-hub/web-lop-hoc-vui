-- ============================================================================
-- SYSTEM DỰ ÁN: LỚP HỌC VUI (EdTech Platform Schema & RLS Policies)
-- Description: Complete PostgreSQL Schema with Supabase Auth, Triggers, RLS
-- ============================================================================

-- 1. BẢNG PROFILES (Lưu thông tin người dùng và Vai trò)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT NOT NULL,
    full_name TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('admin', 'teacher', 'student')) DEFAULT 'student',
    avatar_url TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. BẢNG CLASSES (Quản lý Lớp học)
CREATE TABLE IF NOT EXISTS public.classes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    description TEXT,
    subject TEXT,
    grade TEXT,
    code TEXT UNIQUE NOT NULL,
    teacher_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. BẢNG CLASS_MEMBERS (Danh sách Học sinh trong Lớp)
CREATE TABLE IF NOT EXISTS public.class_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    joined_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_class_student UNIQUE (class_id, student_id)
);

-- 4. BẢNG MATERIALS (Kho Học liệu & Trò chơi Tương tác)
CREATE TABLE IF NOT EXISTS public.materials (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    description TEXT,
    subject TEXT,
    grade TEXT,
    tags TEXT[] DEFAULT '{}',
    type TEXT NOT NULL CHECK (type IN ('document', 'video', 'game_iframe', 'game_html5')),
    file_url TEXT NOT NULL, -- Storage URL hoặc iFrame Link
    access_level TEXT NOT NULL CHECK (access_level IN ('private', 'class', 'public')) DEFAULT 'class',
    author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. BẢNG ASSIGNMENTS (Nhiệm vụ / Bài tập đã giao cho Lớp)
CREATE TABLE IF NOT EXISTS public.assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    material_id UUID NOT NULL REFERENCES public.materials(id) ON DELETE CASCADE,
    class_id UUID NOT NULL REFERENCES public.classes(id) ON DELETE CASCADE,
    instructions TEXT,
    due_date TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. BẢNG STUDENT_PROGRESS (Theo dõi Tiến độ, Điểm số & Thời gian hoàn thành)
CREATE TABLE IF NOT EXISTS public.student_progress (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    assignment_id UUID NOT NULL REFERENCES public.assignments(id) ON DELETE CASCADE,
    student_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    status TEXT NOT NULL CHECK (status IN ('not_started', 'in_progress', 'completed')) DEFAULT 'not_started',
    score NUMERIC DEFAULT 0,
    completion_time_seconds INTEGER DEFAULT 0,
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT unique_assignment_student UNIQUE (assignment_id, student_id)
);

-- ============================================================================
-- INDEXES CHO TỐI ƯU HIỆU NĂNG (PERFORMANCE INDEXES)
-- ============================================================================
CREATE INDEX IF NOT EXISTS idx_classes_code ON public.classes(code);
CREATE INDEX IF NOT EXISTS idx_classes_teacher ON public.classes(teacher_id);
CREATE INDEX IF NOT EXISTS idx_class_members_class ON public.class_members(class_id);
CREATE INDEX IF NOT EXISTS idx_class_members_student ON public.class_members(student_id);
CREATE INDEX IF NOT EXISTS idx_materials_author ON public.materials(author_id);
CREATE INDEX IF NOT EXISTS idx_materials_type ON public.materials(type);
CREATE INDEX IF NOT EXISTS idx_assignments_class ON public.assignments(class_id);
CREATE INDEX IF NOT EXISTS idx_assignments_material ON public.assignments(material_id);
CREATE INDEX IF NOT EXISTS idx_student_progress_assignment ON public.student_progress(assignment_id);
CREATE INDEX IF NOT EXISTS idx_student_progress_student ON public.student_progress(student_id);

-- ============================================================================
-- HÀM VÀ TRIGGER TỰ ĐỘNG KHỞI TẠO PROFILES KHI ĐĂNG KÝ
-- ============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, full_name, role, avatar_url)
    VALUES (
        new.id,
        new.email,
        COALESCE(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
        COALESCE(new.raw_user_meta_data->>'role', 'student'),
        new.raw_user_meta_data->>'avatar_url'
    )
    ON CONFLICT (id) DO UPDATE SET
        email = EXCLUDED.email,
        full_name = EXCLUDED.full_name,
        role = EXCLUDED.role;
    RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger chạy sau khi người dùng tạo tài khoản ở auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- BẬT ROW LEVEL SECURITY (RLS) TRÊN TẤT CẢ CÁC BẢNG
-- ============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.class_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.student_progress ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- HÀM KIỂM TRA ROLE (HELPER FUNCTIONS)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS TEXT AS $$
    SELECT role FROM public.profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- ============================================================================
-- CHÍNH SÁCH BẢO MẬT RLS (RLS POLICIES)
-- ============================================================================

-- --- 1. PROFILES POLICIES ---
DROP POLICY IF EXISTS "Cho phép xem tất cả profiles" ON public.profiles;
CREATE POLICY "Cho phép xem tất cả profiles"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (true);

DROP POLICY IF EXISTS "Cho phép cập nhật profile cá nhân hoặc Admin" ON public.profiles;
CREATE POLICY "Cho phép cập nhật profile cá nhân hoặc Admin"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (id = auth.uid() OR public.get_my_role() = 'admin');

-- --- 2. CLASSES POLICIES ---
DROP POLICY IF EXISTS "Xem danh sách Lớp học" ON public.classes;
CREATE POLICY "Xem danh sách Lớp học"
    ON public.classes FOR SELECT
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR teacher_id = auth.uid()
        OR id IN (SELECT class_id FROM public.class_members WHERE student_id = auth.uid())
    );

DROP POLICY IF EXISTS "Giáo viên và Admin được tạo Lớp" ON public.classes;
CREATE POLICY "Giáo viên và Admin được tạo Lớp"
    ON public.classes FOR INSERT
    TO authenticated
    WITH CHECK (public.get_my_role() IN ('teacher', 'admin'));

DROP POLICY IF EXISTS "Giáo viên sở hữu hoặc Admin được sửa/xóa Lớp" ON public.classes;
CREATE POLICY "Giáo viên sở hữu hoặc Admin được sửa/xóa Lớp"
    ON public.classes FOR ALL
    TO authenticated
    USING (teacher_id = auth.uid() OR public.get_my_role() = 'admin');

-- --- 3. CLASS_MEMBERS POLICIES ---
DROP POLICY IF EXISTS "Xem thành viên Lớp học" ON public.class_members;
CREATE POLICY "Xem thành viên Lớp học"
    ON public.class_members FOR SELECT
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR student_id = auth.uid()
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid())
        OR class_id IN (SELECT class_id FROM public.class_members WHERE student_id = auth.uid())
    );

DROP POLICY IF EXISTS "Thêm thành viên vào Lớp" ON public.class_members;
CREATE POLICY "Thêm thành viên vào Lớp"
    ON public.class_members FOR INSERT
    TO authenticated
    WITH CHECK (
        public.get_my_role() = 'admin'
        OR student_id = auth.uid() -- Học sinh tự nhập Join Code
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid()) -- Giáo viên add
    );

DROP POLICY IF EXISTS "Xóa thành viên Lớp" ON public.class_members;
CREATE POLICY "Xóa thành viên Lớp"
    ON public.class_members FOR DELETE
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR student_id = auth.uid()
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid())
    );

-- --- 4. MATERIALS POLICIES ---
DROP POLICY IF EXISTS "Xem Kho học liệu" ON public.materials;
CREATE POLICY "Xem Kho học liệu"
    ON public.materials FOR SELECT
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR access_level = 'public'
        OR author_id = auth.uid()
        OR id IN (
            SELECT material_id FROM public.assignments a
            JOIN public.class_members cm ON a.class_id = cm.class_id
            WHERE cm.student_id = auth.uid()
        )
    );

DROP POLICY IF EXISTS "Tạo mới Học liệu" ON public.materials;
CREATE POLICY "Tạo mới Học liệu"
    ON public.materials FOR INSERT
    TO authenticated
    WITH CHECK (public.get_my_role() IN ('teacher', 'admin'));

DROP POLICY IF EXISTS "Sửa và xóa Học liệu" ON public.materials;
CREATE POLICY "Sửa và xóa Học liệu"
    ON public.materials FOR ALL
    TO authenticated
    USING (author_id = auth.uid() OR public.get_my_role() = 'admin');

-- --- 5. ASSIGNMENTS POLICIES ---
DROP POLICY IF EXISTS "Xem bài tập được giao" ON public.assignments;
CREATE POLICY "Xem bài tập được giao"
    ON public.assignments FOR SELECT
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid())
        OR class_id IN (SELECT class_id FROM public.class_members WHERE student_id = auth.uid())
    );

DROP POLICY IF EXISTS "Giao bài tập mới" ON public.assignments;
CREATE POLICY "Giao bài tập mới"
    ON public.assignments FOR INSERT
    TO authenticated
    WITH CHECK (
        public.get_my_role() = 'admin'
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid())
    );

DROP POLICY IF EXISTS "Xóa/Sửa bài tập" ON public.assignments;
CREATE POLICY "Xóa/Sửa bài tập"
    ON public.assignments FOR ALL
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR class_id IN (SELECT id FROM public.classes WHERE teacher_id = auth.uid())
    );

-- --- 6. STUDENT_PROGRESS POLICIES ---
DROP POLICY IF EXISTS "Xem tiến độ học tập" ON public.student_progress;
CREATE POLICY "Xem tiến độ học tập"
    ON public.student_progress FOR SELECT
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR student_id = auth.uid()
        OR assignment_id IN (
            SELECT a.id FROM public.assignments a
            JOIN public.classes c ON a.class_id = c.id
            WHERE c.teacher_id = auth.uid()
        )
    );

DROP POLICY IF EXISTS "Ghi nhận và cập nhật tiến độ" ON public.student_progress;
CREATE POLICY "Ghi nhận và cập nhật tiến độ"
    ON public.student_progress FOR ALL
    TO authenticated
    USING (
        public.get_my_role() = 'admin'
        OR student_id = auth.uid()
        OR assignment_id IN (
            SELECT a.id FROM public.assignments a
            JOIN public.classes c ON a.class_id = c.id
            WHERE c.teacher_id = auth.uid()
        )
    );

-- ============================================================================
-- KHỞI TẠO SUPABASE STORAGE BUCKETS (NẾU CHƯA CÓ)
-- ============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES ('materials', 'materials', true)
ON CONFLICT (id) DO NOTHING;

INSERT INTO storage.buckets (id, name, public)
VALUES ('games', 'games', true)
ON CONFLICT (id) DO NOTHING;

-- Policies cho Storage Bucket
DROP POLICY IF EXISTS "Cho phép tải lên tệp vào materials" ON storage.objects;
CREATE POLICY "Cho phép tải lên tệp vào materials"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id IN ('materials', 'games'));

DROP POLICY IF EXISTS "Cho phép xem tệp public" ON storage.objects;
CREATE POLICY "Cho phép xem tệp public"
    ON storage.objects FOR SELECT
    TO authenticated
    USING (bucket_id IN ('materials', 'games'));
