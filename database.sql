--
-- PostgreSQL database dump
--

\restrict xz2yKPfo87AsCQMM6yqTP7Tky1JCRNyV1Uf9wJXhomP4F6TUFglrsV1v74CCXkV

-- Dumped from database version 16.16 (Debian 16.16-1.pgdg12+1)
-- Dumped by pg_dump version 16.16 (Debian 16.16-1.pgdg12+1)

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: vector; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA public;


--
-- Name: EXTENSION vector; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION vector IS 'vector data type and ivfflat and hnsw access methods';


--
-- Name: notify_form_event(); Type: FUNCTION; Schema: public; Owner: gnp
--

CREATE FUNCTION public.notify_form_event() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  fid integer;
  k text;
BEGIN
  IF TG_TABLE_NAME = 'forms' THEN
    fid := NEW.id;
    k := 'form';
  ELSIF TG_TABLE_NAME = 'submissions' THEN
    fid := NEW.form_id;
    k := 'response';
  ELSE -- ai_model_runs
    fid := NEW.form_id;
    k := 'analysis';
  END IF;

  PERFORM pg_notify('form_events', json_build_object('formId', fid, 'kind', k)::text);
  RETURN NULL;
END
$$;


ALTER FUNCTION public.notify_form_event() OWNER TO gnp;

--
-- Name: points_unassign_on_topic_removed(); Type: FUNCTION; Schema: public; Owner: gnp
--

CREATE FUNCTION public.points_unassign_on_topic_removed() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  IF NEW.canonical_topic_id IS NULL AND NEW.processing_status = 'assigned' THEN
    NEW.processing_status := 'unknown';
    NEW.assignment_confidence := NULL;
  END IF;
  RETURN NEW;
END
$$;


ALTER FUNCTION public.points_unassign_on_topic_removed() OWNER TO gnp;

--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: gnp
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$;


ALTER FUNCTION public.set_updated_at() OWNER TO gnp;

--
-- Name: set_updated_at_unless_placement(); Type: FUNCTION; Schema: public; Owner: gnp
--

CREATE FUNCTION public.set_updated_at_unless_placement() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  -- Reordering or moving between folders isn't editing: keep the date.
  IF (to_jsonb(NEW) - 'sort_order' - 'folder_id' - 'parent_folder_id' - 'updated_at')
   = (to_jsonb(OLD) - 'sort_order' - 'folder_id' - 'parent_folder_id' - 'updated_at') THEN
    NEW.updated_at := OLD.updated_at;
  ELSE
    NEW.updated_at := now();
  END IF;
  RETURN NEW;
END $$;


ALTER FUNCTION public.set_updated_at_unless_placement() OWNER TO gnp;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ai_model_runs; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.ai_model_runs (
    id integer NOT NULL,
    form_id integer NOT NULL,
    model_name character varying(100),
    model_version character varying(100),
    embedding_model character varying(100),
    clustering_algorithm character varying(100),
    parameters text,
    status character varying(20) DEFAULT 'running'::character varying NOT NULL,
    error text,
    started_at timestamp with time zone,
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_run_status CHECK (((status)::text = ANY (ARRAY[('running'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text])))
);


ALTER TABLE public.ai_model_runs OWNER TO gnp;

--
-- Name: ai_model_runs_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.ai_model_runs_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.ai_model_runs_id_seq OWNER TO gnp;

--
-- Name: ai_model_runs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.ai_model_runs_id_seq OWNED BY public.ai_model_runs.id;


--
-- Name: answers; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.answers (
    id integer NOT NULL,
    submission_id integer NOT NULL,
    field_id integer NOT NULL,
    answer_text text,
    answer_option_id integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    decomposed_at timestamp with time zone
);


ALTER TABLE public.answers OWNER TO gnp;

--
-- Name: answers_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.answers_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.answers_id_seq OWNER TO gnp;

--
-- Name: answers_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.answers_id_seq OWNED BY public.answers.id;


--
-- Name: canonical_topics; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.canonical_topics (
    id integer NOT NULL,
    form_id integer NOT NULL,
    canonical_name character varying(255),
    canonical_summary text,
    representative_keywords text,
    centroid_vector public.vector(384),
    topic_size integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.canonical_topics OWNER TO gnp;

--
-- Name: canonical_topics_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.canonical_topics_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.canonical_topics_id_seq OWNER TO gnp;

--
-- Name: canonical_topics_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.canonical_topics_id_seq OWNED BY public.canonical_topics.id;


--
-- Name: field_options; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.field_options (
    id integer NOT NULL,
    field_id integer NOT NULL,
    option_label character varying(255),
    option_value character varying(255),
    option_order integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    deleted_at timestamp with time zone
);


ALTER TABLE public.field_options OWNER TO gnp;

--
-- Name: field_options_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.field_options_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.field_options_id_seq OWNER TO gnp;

--
-- Name: field_options_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.field_options_id_seq OWNED BY public.field_options.id;


--
-- Name: folders; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.folders (
    id integer NOT NULL,
    admin_id integer NOT NULL,
    parent_folder_id integer,
    folder_name character varying(255),
    folder_description text,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.folders OWNER TO gnp;

--
-- Name: folders_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.folders_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.folders_id_seq OWNER TO gnp;

--
-- Name: folders_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.folders_id_seq OWNED BY public.folders.id;


--
-- Name: form_allowed_users; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.form_allowed_users (
    id integer NOT NULL,
    form_id integer NOT NULL,
    user_id integer,
    email character varying(255) NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.form_allowed_users OWNER TO gnp;

--
-- Name: form_allowed_users_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.form_allowed_users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.form_allowed_users_id_seq OWNER TO gnp;

--
-- Name: form_allowed_users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.form_allowed_users_id_seq OWNED BY public.form_allowed_users.id;


--
-- Name: form_collaborators; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.form_collaborators (
    id integer NOT NULL,
    form_id integer NOT NULL,
    user_id integer,
    email character varying(255) NOT NULL,
    role character varying(20) DEFAULT 'viewer'::character varying NOT NULL,
    invited_by integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_collaborator_role CHECK (((role)::text = 'viewer'::text))
);


ALTER TABLE public.form_collaborators OWNER TO gnp;

--
-- Name: form_collaborators_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.form_collaborators_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.form_collaborators_id_seq OWNER TO gnp;

--
-- Name: form_collaborators_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.form_collaborators_id_seq OWNED BY public.form_collaborators.id;


--
-- Name: form_fields; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.form_fields (
    id integer NOT NULL,
    form_id integer NOT NULL,
    field_label character varying(255),
    field_type character varying(30),
    section character varying(20) DEFAULT 'feedback'::character varying NOT NULL,
    analyze_with_ai boolean DEFAULT false NOT NULL,
    allow_other boolean DEFAULT false NOT NULL,
    is_required boolean DEFAULT false,
    field_order integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_field_section CHECK (((section)::text = ANY (ARRAY[('demographic'::character varying)::text, ('feedback'::character varying)::text]))),
    CONSTRAINT chk_field_type CHECK (((field_type)::text = ANY (ARRAY[('text'::character varying)::text, ('textarea'::character varying)::text, ('checkbox'::character varying)::text, ('radio'::character varying)::text])))
);


ALTER TABLE public.form_fields OWNER TO gnp;

--
-- Name: form_fields_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.form_fields_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.form_fields_id_seq OWNER TO gnp;

--
-- Name: form_fields_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.form_fields_id_seq OWNED BY public.form_fields.id;


--
-- Name: form_opens; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.form_opens (
    user_id integer NOT NULL,
    form_id integer NOT NULL,
    opened_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.form_opens OWNER TO gnp;

--
-- Name: forms; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.forms (
    id integer NOT NULL,
    admin_id integer NOT NULL,
    folder_id integer,
    organization_id integer,
    form_title character varying(255),
    form_description text,
    cover_image_url text,
    status character varying(20) DEFAULT 'draft'::character varying NOT NULL,
    accepting_responses boolean DEFAULT true NOT NULL,
    published_at timestamp with time zone,
    public_token uuid DEFAULT gen_random_uuid() NOT NULL,
    access_type character varying(30) DEFAULT 'organization'::character varying NOT NULL,
    record_name boolean DEFAULT false,
    one_response_per_person boolean DEFAULT false,
    sort_order integer DEFAULT 0 NOT NULL,
    start_date timestamp with time zone,
    end_date timestamp with time zone,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    url_id uuid DEFAULT gen_random_uuid() NOT NULL,
    show_names_to_viewers boolean DEFAULT false NOT NULL,
    CONSTRAINT chk_access_type CHECK (((access_type)::text = ANY (ARRAY[('public'::character varying)::text, ('organization'::character varying)::text, ('specific'::character varying)::text]))),
    CONSTRAINT chk_form_status CHECK (((status)::text = ANY (ARRAY[('draft'::character varying)::text, ('active'::character varying)::text, ('closed'::character varying)::text, ('archived'::character varying)::text])))
);


ALTER TABLE public.forms OWNER TO gnp;

--
-- Name: forms_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.forms_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.forms_id_seq OWNER TO gnp;

--
-- Name: forms_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.forms_id_seq OWNED BY public.forms.id;


--
-- Name: organizations; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.organizations (
    id integer NOT NULL,
    organization_name character varying(255),
    organization_domain character varying(255),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);


ALTER TABLE public.organizations OWNER TO gnp;

--
-- Name: organizations_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.organizations_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.organizations_id_seq OWNER TO gnp;

--
-- Name: organizations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.organizations_id_seq OWNED BY public.organizations.id;


--
-- Name: points; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.points (
    id integer NOT NULL,
    answer_id integer NOT NULL,
    canonical_topic_id integer,
    point_text text NOT NULL,
    embedding public.vector(384),
    sentiment_label character varying(20),
    assignment_confidence real,
    processing_status character varying(20) DEFAULT 'pending'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    violation_status character varying(20),
    violation_reviewed_by integer,
    violation_reviewed_at timestamp with time zone,
    violation_type character varying(20),
    violation_reviewed_status character varying(20),
    CONSTRAINT chk_processing CHECK (((processing_status)::text = ANY (ARRAY[('pending'::character varying)::text, ('assigned'::character varying)::text, ('unknown'::character varying)::text, ('clustered'::character varying)::text]))),
    CONSTRAINT chk_sentiment CHECK (((sentiment_label)::text = ANY (ARRAY[('positive'::character varying)::text, ('neutral'::character varying)::text, ('negative'::character varying)::text]))),
    CONSTRAINT chk_status_topic CHECK ((((processing_status)::text = 'assigned'::text) = (canonical_topic_id IS NOT NULL))),
    CONSTRAINT chk_violation_reviewed_status CHECK (((violation_reviewed_status)::text = ANY (ARRAY[('none'::character varying)::text, ('possible'::character varying)::text, ('violation'::character varying)::text, ('confirmed'::character varying)::text, ('dismissed'::character varying)::text]))),
    CONSTRAINT chk_violation_status CHECK (((violation_status)::text = ANY (ARRAY[('none'::character varying)::text, ('possible'::character varying)::text, ('violation'::character varying)::text]))),
    CONSTRAINT chk_violation_type CHECK (((violation_type)::text = ANY (ARRAY[('none'::character varying)::text, ('legal'::character varying)::text, ('moral'::character varying)::text, ('ethics'::character varying)::text])))
);


ALTER TABLE public.points OWNER TO gnp;

--
-- Name: points_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.points_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.points_id_seq OWNER TO gnp;

--
-- Name: points_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.points_id_seq OWNED BY public.points.id;


--
-- Name: submissions; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.submissions (
    id integer NOT NULL,
    form_id integer NOT NULL,
    user_id integer,
    anonymous_code character varying(100),
    respondent_name character varying(255),
    submission_status character varying(30) DEFAULT 'submitted'::character varying NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_submission_status CHECK (((submission_status)::text = ANY (ARRAY[('submitted'::character varying)::text, ('processing'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text])))
);


ALTER TABLE public.submissions OWNER TO gnp;

--
-- Name: submissions_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.submissions_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.submissions_id_seq OWNER TO gnp;

--
-- Name: submissions_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.submissions_id_seq OWNED BY public.submissions.id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: gnp
--

CREATE TABLE public.users (
    id integer NOT NULL,
    full_name character varying(255),
    email character varying(255) NOT NULL,
    password character varying(255),
    role character varying(50),
    organization_id integer,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    avatar_key text,
    CONSTRAINT chk_role CHECK (((role)::text = ANY (ARRAY[('user'::character varying)::text, ('staff'::character varying)::text, ('admin'::character varying)::text, ('superadmin'::character varying)::text])))
);


ALTER TABLE public.users OWNER TO gnp;

--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: gnp
--

CREATE SEQUENCE public.users_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_id_seq OWNER TO gnp;

--
-- Name: users_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: gnp
--

ALTER SEQUENCE public.users_id_seq OWNED BY public.users.id;


--
-- Name: ai_model_runs id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.ai_model_runs ALTER COLUMN id SET DEFAULT nextval('public.ai_model_runs_id_seq'::regclass);


--
-- Name: answers id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.answers ALTER COLUMN id SET DEFAULT nextval('public.answers_id_seq'::regclass);


--
-- Name: canonical_topics id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.canonical_topics ALTER COLUMN id SET DEFAULT nextval('public.canonical_topics_id_seq'::regclass);


--
-- Name: field_options id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.field_options ALTER COLUMN id SET DEFAULT nextval('public.field_options_id_seq'::regclass);


--
-- Name: folders id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.folders ALTER COLUMN id SET DEFAULT nextval('public.folders_id_seq'::regclass);


--
-- Name: form_allowed_users id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_allowed_users ALTER COLUMN id SET DEFAULT nextval('public.form_allowed_users_id_seq'::regclass);


--
-- Name: form_collaborators id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_collaborators ALTER COLUMN id SET DEFAULT nextval('public.form_collaborators_id_seq'::regclass);


--
-- Name: form_fields id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_fields ALTER COLUMN id SET DEFAULT nextval('public.form_fields_id_seq'::regclass);


--
-- Name: forms id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms ALTER COLUMN id SET DEFAULT nextval('public.forms_id_seq'::regclass);


--
-- Name: organizations id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.organizations ALTER COLUMN id SET DEFAULT nextval('public.organizations_id_seq'::regclass);


--
-- Name: points id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.points ALTER COLUMN id SET DEFAULT nextval('public.points_id_seq'::regclass);


--
-- Name: submissions id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.submissions ALTER COLUMN id SET DEFAULT nextval('public.submissions_id_seq'::regclass);


--
-- Name: users id; Type: DEFAULT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.users ALTER COLUMN id SET DEFAULT nextval('public.users_id_seq'::regclass);


--
-- Data for Name: ai_model_runs; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.ai_model_runs (id, form_id, model_name, model_version, embedding_model, clustering_algorithm, parameters, status, error, started_at, completed_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: answers; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.answers (id, submission_id, field_id, answer_text, answer_option_id, created_at, updated_at, decomposed_at) FROM stdin;
2	3	2	\N	2	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
3	3	3	\N	6	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
4	3	4	\N	10	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
5	3	5	\N	12	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
6	3	6	\N	19	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
7	3	7	\N	23	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
8	3	7	\N	24	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
9	3	7	\N	26	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.440889+00	\N
10	3	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.442419+00	\N
11	4	2	\N	4	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
12	4	3	\N	6	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
13	4	4	\N	10	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
14	4	5	\N	15	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
15	4	6	\N	19	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
16	4	7	\N	25	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
17	4	7	\N	26	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.445499+00	\N
18	4	9	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.446494+00	\N
19	5	2	\N	4	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
20	5	3	\N	6	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
21	5	4	\N	11	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
22	5	5	\N	13	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
23	5	6	\N	20	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
24	5	7	\N	26	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
25	5	7	\N	21	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448898+00	\N
26	5	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.449936+00	\N
27	5	9	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.451446+00	\N
28	6	2	\N	4	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
29	6	3	\N	7	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
30	6	4	\N	11	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
31	6	5	\N	13	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
32	6	6	\N	19	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
33	6	7	\N	24	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
34	6	7	\N	26	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453801+00	\N
35	6	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.454628+00	\N
36	7	2	\N	1	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
37	7	3	\N	8	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
38	7	4	\N	9	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
39	7	5	\N	15	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
40	7	6	\N	18	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
41	7	7	\N	24	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.456986+00	\N
42	7	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.457812+00	\N
43	7	9	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.45943+00	\N
44	8	2	\N	3	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
45	8	3	\N	8	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
46	8	4	\N	9	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
47	8	5	\N	12	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
48	8	6	\N	19	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
49	8	7	\N	24	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.461644+00	\N
50	8	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.462498+00	\N
51	8	9	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.464089+00	\N
52	9	2	\N	3	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
53	9	3	\N	6	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
54	9	4	\N	10	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
55	9	5	\N	14	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
56	9	6	\N	17	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
57	9	7	\N	26	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
58	9	7	\N	23	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
59	9	7	\N	21	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.466829+00	\N
60	9	8	Honestly the curriculum is fine, I just wish there were more project-based courses earlier on.	\N	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.467657+00	\N
61	10	2	\N	1	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
62	10	3	\N	8	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
63	10	4	\N	11	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
64	10	5	\N	14	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
65	10	6	\N	18	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
66	10	7	\N	21	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
67	10	7	\N	23	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
68	10	7	\N	22	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.46988+00	\N
69	10	8	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.470793+00	\N
70	10	9	Please add monitors to the common rooms so we can actually pair-program there.	\N	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.472134+00	\N
71	11	2	\N	1	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
72	11	3	\N	7	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
73	11	4	\N	9	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
74	11	5	\N	13	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
75	11	6	\N	19	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
76	11	7	\N	24	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
77	11	7	\N	22	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
78	11	7	\N	25	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
79	11	7	\N	21	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.474321+00	\N
80	11	8	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.475105+00	\N
81	11	9	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.476511+00	\N
82	12	2	\N	4	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
83	12	3	\N	5	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
84	12	4	\N	9	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
85	12	5	\N	13	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
86	12	6	\N	18	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
87	12	7	\N	24	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479083+00	\N
88	12	9	Air conditioning in the main lecture hall is way too cold, everyone brings a jacket. In LX it's the opposite.	\N	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.479823+00	\N
89	13	2	\N	1	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
90	13	3	\N	5	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
91	13	4	\N	10	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
92	13	5	\N	12	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
93	13	6	\N	18	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
94	13	7	\N	21	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
95	13	7	\N	24	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
96	13	7	\N	25	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
97	13	7	\N	22	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.482136+00	\N
98	13	8	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.483571+00	\N
99	13	9	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.484951+00	\N
100	14	2	\N	1	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
101	14	3	\N	5	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
102	14	4	\N	9	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
103	14	5	\N	14	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
104	14	6	\N	18	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
105	14	7	\N	26	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
106	14	7	\N	24	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
107	14	7	\N	21	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
108	14	7	\N	23	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.487259+00	\N
109	14	8	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.48822+00	\N
110	14	9	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.489659+00	\N
111	15	2	\N	2	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
112	15	3	\N	8	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
113	15	4	\N	10	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
114	15	5	\N	14	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
115	15	6	\N	16	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
116	15	7	\N	24	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
117	15	7	\N	22	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
118	15	7	\N	26	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491837+00	\N
119	15	8	Honestly the curriculum is fine, I just wish there were more project-based courses earlier on.	\N	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.492746+00	\N
120	15	9	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.494115+00	\N
121	16	2	\N	1	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
122	16	3	\N	5	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
123	16	4	\N	9	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
124	16	5	\N	13	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
125	16	6	\N	18	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
126	16	7	\N	21	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
127	16	7	\N	25	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.496234+00	\N
128	16	8	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.49699+00	\N
129	16	9	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.498253+00	\N
130	17	2	\N	3	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
131	17	3	\N	6	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
132	17	4	\N	9	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
133	17	5	\N	13	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
134	17	6	\N	18	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
135	17	7	\N	26	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
136	17	7	\N	25	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.500425+00	\N
137	17	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.501224+00	\N
138	17	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.502982+00	\N
139	18	2	\N	4	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
140	18	3	\N	5	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
141	18	4	\N	10	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
142	18	5	\N	13	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
143	18	6	\N	19	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
144	18	7	\N	24	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.505335+00	\N
145	18	8	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.506299+00	\N
146	18	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.507748+00	\N
147	19	2	\N	2	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
148	19	3	\N	5	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
149	19	4	\N	9	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
150	19	5	\N	13	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
151	19	6	\N	17	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
152	19	7	\N	23	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
153	19	7	\N	24	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
154	19	7	\N	26	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509905+00	\N
155	19	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.510633+00	\N
156	20	2	\N	1	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
157	20	3	\N	6	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
158	20	4	\N	9	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
159	20	5	\N	13	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
160	20	6	\N	17	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
161	20	7	\N	24	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512734+00	\N
162	20	8	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.513513+00	\N
163	20	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.51484+00	\N
164	21	2	\N	3	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
165	21	3	\N	7	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
166	21	4	\N	9	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
167	21	5	\N	13	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
168	21	6	\N	18	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
169	21	7	\N	24	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
170	21	7	\N	22	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
171	21	7	\N	25	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
172	21	7	\N	21	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51693+00	\N
173	21	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.517893+00	\N
174	21	9	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.519215+00	\N
175	22	2	\N	1	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
176	22	3	\N	8	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
177	22	4	\N	10	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
178	22	5	\N	13	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
179	22	6	\N	20	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
180	22	7	\N	21	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
181	22	7	\N	22	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.521414+00	\N
182	23	2	\N	3	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
183	23	3	\N	8	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
184	23	4	\N	9	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
185	23	5	\N	12	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
186	23	6	\N	19	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
187	23	7	\N	26	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
188	23	7	\N	21	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.52352+00	\N
189	23	9	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.524206+00	\N
190	24	2	\N	4	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
191	24	3	\N	7	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
192	24	4	\N	10	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
193	24	5	\N	14	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
194	24	6	\N	17	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
195	24	7	\N	26	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
196	24	7	\N	22	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.526287+00	\N
197	24	9	Air conditioning in the main lecture hall is way too cold, everyone brings a jacket. In LX it's the opposite.	\N	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.527199+00	\N
198	25	2	\N	1	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
199	25	3	\N	6	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
200	25	4	\N	9	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
201	25	5	\N	15	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
202	25	6	\N	19	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
203	25	7	\N	24	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
204	25	7	\N	21	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
205	25	7	\N	25	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.52927+00	\N
407	48	7	\N	23	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
206	25	9	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.530056+00	\N
207	26	2	\N	1	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
208	26	3	\N	8	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
209	26	4	\N	11	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
210	26	5	\N	12	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
211	26	6	\N	16	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
212	26	7	\N	25	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
213	26	7	\N	21	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
214	26	7	\N	22	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
215	26	7	\N	26	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.532358+00	\N
216	26	9	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.533161+00	\N
217	27	2	\N	3	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
218	27	3	\N	5	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
219	27	4	\N	11	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
220	27	5	\N	14	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
221	27	6	\N	19	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
222	27	7	\N	22	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
223	27	7	\N	26	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.535302+00	\N
224	27	8	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.536217+00	\N
225	27	9	Please add monitors to the common rooms so we can actually pair-program there.	\N	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.537598+00	\N
226	28	2	\N	4	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
227	28	3	\N	5	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
228	28	4	\N	9	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
229	28	5	\N	13	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
230	28	6	\N	19	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
231	28	7	\N	26	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.53975+00	\N
232	28	9	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.54126+00	\N
233	29	2	\N	1	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
234	29	3	\N	5	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
235	29	4	\N	10	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
236	29	5	\N	13	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
237	29	6	\N	17	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
238	29	7	\N	21	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
239	29	7	\N	25	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.543754+00	\N
240	29	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.544534+00	\N
241	29	9	Cafeteria queues at lunch are 15+ minutes and it closes too early for evening classes.	\N	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.545902+00	\N
242	30	2	\N	4	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
243	30	3	\N	5	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
244	30	4	\N	9	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
245	30	5	\N	13	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
246	30	6	\N	19	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
247	30	7	\N	21	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
248	30	7	\N	23	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
249	30	7	\N	24	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.548074+00	\N
250	30	8	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.549106+00	\N
251	30	9	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.550474+00	\N
252	31	2	\N	1	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
253	31	3	\N	5	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
254	31	4	\N	10	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
255	31	5	\N	12	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
256	31	6	\N	20	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
257	31	7	\N	26	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
258	31	7	\N	24	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
259	31	7	\N	25	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
260	31	7	\N	22	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.552582+00	\N
261	31	8	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.553328+00	\N
262	32	2	\N	3	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
263	32	3	\N	6	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
264	32	4	\N	9	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
265	32	5	\N	13	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
266	32	6	\N	19	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
267	32	7	\N	26	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55542+00	\N
268	32	8	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55613+00	\N
269	32	9	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.557403+00	\N
270	33	2	\N	4	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
271	33	3	\N	7	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
272	33	4	\N	11	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
273	33	5	\N	13	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
274	33	6	\N	17	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
275	33	7	\N	22	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
276	33	7	\N	24	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
277	33	7	\N	21	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
278	33	7	\N	25	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56008+00	\N
279	33	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.560819+00	\N
280	34	2	\N	1	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
281	34	3	\N	6	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
282	34	4	\N	10	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
283	34	5	\N	13	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
284	34	6	\N	18	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
285	34	7	\N	23	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
286	34	7	\N	26	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
287	34	7	\N	22	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
288	34	7	\N	25	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.562995+00	\N
289	34	8	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.563754+00	\N
290	34	9	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.565062+00	\N
291	35	2	\N	1	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
292	35	3	\N	7	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
293	35	4	\N	9	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
294	35	5	\N	13	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
295	35	6	\N	16	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
296	35	7	\N	22	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
297	35	7	\N	24	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
298	35	7	\N	21	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.567149+00	\N
299	35	8	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.568055+00	\N
300	35	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.56931+00	\N
301	36	2	\N	3	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
302	36	3	\N	8	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
303	36	4	\N	9	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
304	36	5	\N	13	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
305	36	6	\N	18	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
306	36	7	\N	25	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.571337+00	\N
307	36	8	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.572009+00	\N
308	36	9	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.574422+00	\N
309	37	2	\N	1	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
310	37	3	\N	6	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
311	37	4	\N	10	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
312	37	5	\N	15	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
313	37	6	\N	19	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
314	37	7	\N	23	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.576505+00	\N
315	37	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.577252+00	\N
316	37	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.578897+00	\N
317	38	2	\N	1	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
318	38	3	\N	5	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
319	38	4	\N	9	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
320	38	5	\N	13	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
321	38	6	\N	18	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
322	38	7	\N	23	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.581731+00	\N
323	38	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.583093+00	\N
324	39	2	\N	2	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
325	39	3	\N	5	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
326	39	4	\N	9	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
327	39	5	\N	12	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
328	39	6	\N	17	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
329	39	7	\N	21	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.585138+00	\N
330	40	2	\N	1	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
331	40	3	\N	8	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
332	40	4	\N	9	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
333	40	5	\N	12	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
334	40	6	\N	20	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
335	40	7	\N	21	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.586501+00	\N
336	40	8	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.587194+00	\N
337	40	9	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.588428+00	\N
338	41	2	\N	1	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
339	41	3	\N	7	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
340	41	4	\N	9	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
341	41	5	\N	12	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
342	41	6	\N	19	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
343	41	7	\N	21	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
344	41	7	\N	22	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
345	41	7	\N	26	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
346	41	7	\N	24	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.591699+00	\N
347	41	8	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.592641+00	\N
348	42	2	\N	2	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
349	42	3	\N	7	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
350	42	4	\N	10	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
351	42	5	\N	12	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
352	42	6	\N	19	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
353	42	7	\N	22	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
354	42	7	\N	25	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
355	42	7	\N	21	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.59475+00	\N
356	42	9	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.595454+00	\N
357	43	2	\N	3	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
358	43	3	\N	7	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
359	43	4	\N	10	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
360	43	5	\N	12	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
361	43	6	\N	18	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
362	43	7	\N	26	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.597579+00	\N
363	43	8	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.59859+00	\N
364	43	9	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.599891+00	\N
365	44	2	\N	1	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
366	44	3	\N	5	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
367	44	4	\N	10	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
368	44	5	\N	13	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
369	44	6	\N	17	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
370	44	7	\N	24	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
371	44	7	\N	22	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
372	44	7	\N	23	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.602115+00	\N
373	44	8	The fundamentals (data structures, algorithms, OS) are solid and I'm glad they're mandatory.	\N	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.603006+00	\N
374	45	2	\N	3	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
375	45	3	\N	5	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
376	45	4	\N	9	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
377	45	5	\N	12	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
378	45	6	\N	19	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
379	45	7	\N	22	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
380	45	7	\N	21	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605097+00	\N
381	45	8	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.605846+00	\N
382	45	9	Please add monitors to the common rooms so we can actually pair-program there.	\N	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.607107+00	\N
383	46	2	\N	1	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
384	46	3	\N	6	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
385	46	4	\N	10	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
386	46	5	\N	12	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
387	46	6	\N	18	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
388	46	7	\N	25	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.609149+00	\N
389	46	8	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.60981+00	\N
390	46	9	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.61103+00	\N
391	47	2	\N	3	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
392	47	3	\N	6	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
393	47	4	\N	10	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
394	47	5	\N	13	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
395	47	6	\N	19	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
396	47	7	\N	25	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612962+00	\N
397	47	8	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.613868+00	\N
398	47	9	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.615329+00	\N
399	48	2	\N	4	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
400	48	3	\N	5	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
401	48	4	\N	9	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
402	48	5	\N	13	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
403	48	6	\N	18	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
404	48	7	\N	26	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
405	48	7	\N	22	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
406	48	7	\N	21	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.617981+00	\N
408	48	8	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.61876+00	\N
409	48	9	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.620256+00	\N
410	49	2	\N	1	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
411	49	3	\N	6	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
412	49	4	\N	9	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
413	49	5	\N	12	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
414	49	6	\N	18	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
415	49	7	\N	22	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
416	49	7	\N	21	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
417	49	7	\N	24	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
418	49	7	\N	25	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.622379+00	\N
419	49	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.623325+00	\N
420	50	2	\N	1	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
421	50	3	\N	8	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
422	50	4	\N	11	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
423	50	5	\N	13	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
424	50	6	\N	18	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
425	50	7	\N	24	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
426	50	7	\N	25	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
427	50	7	\N	26	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
428	50	7	\N	21	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.62544+00	\N
429	50	9	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.626206+00	\N
430	51	2	\N	2	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
431	51	3	\N	8	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
432	51	4	\N	9	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
433	51	5	\N	15	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
434	51	6	\N	18	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
435	51	7	\N	24	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
436	51	7	\N	22	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
437	51	7	\N	26	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
438	51	7	\N	25	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.62838+00	\N
439	51	8	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.629212+00	\N
440	51	9	Please add monitors to the common rooms so we can actually pair-program there.	\N	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.630548+00	\N
441	52	2	\N	1	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
442	52	3	\N	6	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
443	52	4	\N	10	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
444	52	5	\N	13	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
445	52	6	\N	19	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
446	52	7	\N	21	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.632628+00	\N
447	52	8	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.633743+00	\N
448	52	9	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.635111+00	\N
449	53	2	\N	3	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
450	53	3	\N	5	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
451	53	4	\N	11	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
452	53	5	\N	13	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
453	53	6	\N	16	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
454	53	7	\N	26	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637213+00	\N
455	53	8	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.637922+00	\N
456	53	9	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.639228+00	\N
457	54	2	\N	2	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
458	54	3	\N	7	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
459	54	4	\N	9	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
460	54	5	\N	12	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
461	54	6	\N	19	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
462	54	7	\N	21	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
463	54	7	\N	24	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
464	54	7	\N	26	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.641214+00	\N
465	55	2	\N	1	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
466	55	3	\N	7	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
467	55	4	\N	9	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
468	55	5	\N	12	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
469	55	6	\N	18	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
470	55	7	\N	22	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
471	55	7	\N	26	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
472	55	7	\N	23	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.642709+00	\N
473	55	8	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.643617+00	\N
474	55	9	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.644855+00	\N
475	56	2	\N	4	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
476	56	3	\N	5	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
477	56	4	\N	9	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
478	56	5	\N	14	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
479	56	6	\N	18	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
480	56	7	\N	25	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
481	56	7	\N	21	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
482	56	7	\N	26	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.64688+00	\N
483	57	2	\N	2	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
484	57	3	\N	7	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
485	57	4	\N	10	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
486	57	5	\N	13	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
487	57	6	\N	19	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
488	57	7	\N	22	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
489	57	7	\N	24	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.648315+00	\N
490	57	8	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.649062+00	\N
491	58	10	\N	30	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
492	58	11	\N	32	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
493	58	12	\N	34	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
494	58	12	\N	35	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
495	58	12	\N	36	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
496	58	13	My manager actually listens when I raise something.	\N	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
497	59	10	\N	29	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
498	59	11	\N	31	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
499	59	12	\N	34	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
500	59	12	\N	35	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
501	59	12	\N	36	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
502	59	13	Night shift overtime is paid a month late, which makes budgeting really hard when rent is due on the first.	\N	2026-09-01 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
503	60	10	\N	28	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
504	60	11	\N	31	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
505	60	12	\N	34	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
506	60	12	\N	35	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
507	60	12	\N	36	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
508	60	13	Swapped a shift with Nok this week and it was approved the same afternoon. No complaints.	\N	2026-09-01 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
509	61	10	\N	28	2026-09-01 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
510	61	11	\N	31	2026-09-01 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
511	61	12	\N	35	2026-09-01 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
512	61	12	\N	36	2026-09-01 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
513	61	13	First week was great, but nobody showed me the HR system.	\N	2026-09-01 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
514	62	10	\N	27	2026-09-02 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
515	62	11	\N	32	2026-09-02 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
516	62	12	\N	36	2026-09-02 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
517	62	13	The buddy system made my first month much easier.	\N	2026-09-02 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
518	63	10	\N	27	2026-09-02 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
519	63	11	\N	31	2026-09-02 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
520	64	10	\N	30	2026-09-02 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
521	64	11	\N	31	2026-09-02 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
522	65	10	\N	29	2026-09-02 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
523	65	11	\N	31	2026-09-02 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
524	66	10	\N	28	2026-09-03 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
525	66	11	\N	32	2026-09-03 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
526	66	13	Nobody has ever explained how overtime is rounded.	\N	2026-09-03 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
527	67	10	\N	27	2026-09-03 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
528	67	11	\N	31	2026-09-03 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
529	67	13	Getting a swap approved takes days if my supervisor is away.	\N	2026-09-03 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
530	68	10	\N	27	2026-09-03 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
531	68	11	\N	31	2026-09-03 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
532	68	13	My manager is fine, but our one-to-ones keep getting cancelled.	\N	2026-09-03 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
533	69	10	\N	30	2026-09-03 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
534	69	11	\N	31	2026-09-03 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
535	69	13	My supervisor checks in every week. It helps more than I expected.	\N	2026-09-03 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
536	70	10	\N	28	2026-09-04 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
537	70	11	\N	31	2026-09-04 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
538	70	13	Overtime on my payslip never matches what I worked.	\N	2026-09-04 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
539	71	10	\N	27	2026-09-04 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
540	71	11	\N	31	2026-09-04 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
541	71	13	All good.	\N	2026-09-04 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
542	72	10	\N	29	2026-09-04 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
543	72	11	\N	32	2026-09-04 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
544	73	10	\N	28	2026-09-04 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
545	73	11	\N	31	2026-09-04 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
546	74	10	\N	27	2026-09-05 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
547	74	11	\N	32	2026-09-05 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
548	74	13	Meetings with our team lead feel tense.	\N	2026-09-05 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
549	75	10	\N	30	2026-09-05 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
550	75	11	\N	31	2026-09-05 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
551	75	13	Overtime pay is wrong again.	\N	2026-09-05 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
552	76	10	\N	29	2026-09-05 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
553	76	11	\N	31	2026-09-05 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
554	76	12	\N	36	2026-09-05 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
555	77	10	\N	28	2026-09-05 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
556	77	11	\N	31	2026-09-05 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
557	77	12	\N	36	2026-09-05 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
558	78	10	\N	28	2026-09-06 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
559	78	11	\N	32	2026-09-06 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
560	78	12	\N	36	2026-09-06 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
561	78	13	I waited four days for a swap to be approved and ended up working the shift anyway.	\N	2026-09-06 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
562	79	10	\N	27	2026-09-06 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
563	79	11	\N	31	2026-09-06 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
564	79	12	\N	36	2026-09-06 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
565	80	10	\N	27	2026-09-06 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
566	80	11	\N	31	2026-09-06 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
567	80	12	\N	36	2026-09-06 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
568	81	10	\N	30	2026-09-06 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
569	81	11	\N	31	2026-09-06 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
570	81	12	\N	36	2026-09-06 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
571	82	10	\N	29	2026-09-07 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
572	82	11	\N	32	2026-09-07 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
573	82	12	\N	36	2026-09-07 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
574	83	10	\N	28	2026-09-07 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
575	83	11	\N	31	2026-09-07 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
576	83	12	\N	36	2026-09-07 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
577	83	13	My manager is hard to reach on night shifts.	\N	2026-09-07 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
578	84	10	\N	28	2026-09-07 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
579	84	11	\N	31	2026-09-07 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
580	84	12	\N	36	2026-09-07 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
581	85	10	\N	27	2026-09-08 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
582	85	11	\N	31	2026-09-08 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
583	85	12	\N	36	2026-09-08 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
584	86	10	\N	27	2026-09-08 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
585	86	11	\N	32	2026-09-08 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
586	86	12	\N	36	2026-09-08 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
587	86	13	Training was rushed; I learned the system from a colleague.	\N	2026-09-08 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
588	87	10	\N	30	2026-09-08 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
589	87	11	\N	31	2026-09-08 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
590	87	12	\N	34	2026-09-08 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
591	88	10	\N	29	2026-09-08 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
592	88	11	\N	31	2026-09-08 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
593	88	12	\N	34	2026-09-08 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
594	89	10	\N	27	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
595	89	11	\N	31	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
596	89	12	\N	33	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
597	89	12	\N	34	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
598	89	12	\N	35	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
599	89	13	Payroll helpdesk was quick to reply this time.	\N	2026-09-09 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
600	90	10	\N	28	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
601	90	11	\N	31	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
602	90	12	\N	33	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
603	90	12	\N	34	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
604	90	12	\N	35	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
605	90	13	Overtime is a mystery.	\N	2026-09-09 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
606	91	10	\N	28	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
607	91	11	\N	32	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
608	91	12	\N	33	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
609	91	12	\N	34	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
610	91	12	\N	35	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
611	91	13	Our team lead jokes about which of us are "too old" to learn the new system.	\N	2026-09-09 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
612	92	10	\N	27	2026-09-09 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
613	92	11	\N	31	2026-09-09 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
614	92	12	\N	33	2026-09-09 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
615	92	12	\N	34	2026-09-09 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
616	92	12	\N	35	2026-09-09 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
617	93	10	\N	30	2026-09-10 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
618	93	11	\N	31	2026-09-10 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
619	93	12	\N	33	2026-09-10 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
620	93	12	\N	34	2026-09-10 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
621	94	10	\N	29	2026-09-10 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
622	94	11	\N	32	2026-09-10 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
623	94	12	\N	33	2026-09-10 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
624	94	12	\N	34	2026-09-10 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
625	94	13	Swaps are fine if your manager is in, slow if they are on leave.	\N	2026-09-10 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
626	95	10	\N	28	2026-09-10 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
627	95	11	\N	31	2026-09-10 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
628	95	12	\N	33	2026-09-10 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
629	95	12	\N	34	2026-09-10 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
630	95	13	Nothing to add, thanks.	\N	2026-09-10 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
631	96	10	\N	27	2026-09-10 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
632	96	11	\N	31	2026-09-10 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
633	96	12	\N	33	2026-09-10 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
634	96	12	\N	34	2026-09-10 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
635	97	10	\N	27	2026-09-11 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
636	97	11	\N	31	2026-09-11 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
637	97	12	\N	33	2026-09-11 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
638	97	12	\N	34	2026-09-11 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
639	98	10	\N	30	2026-09-11 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
640	98	11	\N	32	2026-09-11 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
641	98	12	\N	33	2026-09-11 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
642	98	12	\N	34	2026-09-11 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
643	99	10	\N	29	2026-09-11 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
644	99	11	\N	31	2026-09-11 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
645	99	12	\N	33	2026-09-11 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
646	99	12	\N	34	2026-09-11 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
647	99	13	Payroll answers my emails, but the numbers are still wrong.	\N	2026-09-11 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
648	100	10	\N	28	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
649	100	11	\N	31	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
650	100	12	\N	33	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
651	100	12	\N	34	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
652	100	12	\N	36	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
653	100	13	Swapping a shift still means three emails and a phone call.	\N	2026-09-11 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
654	101	10	\N	27	2026-09-12 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
655	101	11	\N	32	2026-09-12 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
656	101	12	\N	33	2026-09-12 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
657	101	12	\N	34	2026-09-12 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
658	101	12	\N	36	2026-09-12 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
659	102	10	\N	27	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
660	102	11	\N	31	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
661	102	12	\N	33	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
662	102	12	\N	34	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
663	102	12	\N	36	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
664	102	13	I put in a swap on Monday and heard back on Thursday. It worked out, but only just.	\N	2026-09-12 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
665	103	10	\N	30	2026-09-12 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
666	103	11	\N	31	2026-09-12 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
667	103	12	\N	33	2026-09-12 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
668	103	12	\N	36	2026-09-12 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
669	104	10	\N	28	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
670	104	11	\N	31	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
671	104	12	\N	33	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
672	104	12	\N	34	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
673	104	12	\N	36	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
674	104	13	My buddy checked in every day of my first week. Really appreciated it.	\N	2026-09-12 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
675	105	10	\N	29	2026-09-13 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
676	105	11	\N	31	2026-09-13 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
677	105	12	\N	33	2026-09-13 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
678	105	12	\N	36	2026-09-13 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
679	106	10	\N	28	2026-09-13 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
680	106	11	\N	32	2026-09-13 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
681	106	12	\N	33	2026-09-13 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
682	106	12	\N	36	2026-09-13 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
683	106	13	I worked 9 hours of overtime in August and was paid for 6. When I asked, I was told overtime is rounded down to the nearest half day, which nobody mentioned when I signed up for the extra shifts.	\N	2026-09-13 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
684	107	10	\N	28	2026-09-13 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
685	107	11	\N	31	2026-09-13 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
686	107	12	\N	33	2026-09-13 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
687	107	12	\N	36	2026-09-13 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
688	107	13	When I raised the rota problem, my manager fixed it the same day.	\N	2026-09-13 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
689	108	10	\N	27	2026-09-14 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
690	108	11	\N	31	2026-09-14 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
691	108	12	\N	33	2026-09-14 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
692	108	12	\N	36	2026-09-14 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
693	109	10	\N	27	2026-09-14 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
694	109	11	\N	31	2026-09-14 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
695	109	12	\N	33	2026-09-14 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
696	109	12	\N	36	2026-09-14 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
697	110	10	\N	30	2026-09-14 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
698	110	11	\N	32	2026-09-14 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
699	110	12	\N	33	2026-09-14 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
700	110	12	\N	36	2026-09-14 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
701	111	10	\N	28	2026-09-15 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
702	111	11	\N	31	2026-09-15 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
703	111	12	\N	33	2026-09-15 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
704	112	10	\N	28	2026-09-15 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
705	112	11	\N	31	2026-09-15 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
706	112	12	\N	33	2026-09-15 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
707	113	10	\N	27	2026-09-15 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
708	113	11	\N	32	2026-09-15 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
709	113	12	\N	33	2026-09-15 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
710	114	10	\N	29	2026-09-15 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
711	114	11	\N	32	2026-09-15 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
712	114	12	\N	33	2026-09-15 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
713	114	13	Induction was short but clear.	\N	2026-09-15 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
714	115	10	\N	27	2026-09-16 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
715	115	11	\N	32	2026-09-16 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
716	115	12	\N	33	2026-09-16 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
717	116	10	\N	30	2026-09-16 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
718	116	11	\N	31	2026-09-16 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
719	116	12	\N	33	2026-09-16 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
720	117	10	\N	29	2026-09-16 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
721	117	11	\N	31	2026-09-16 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
722	117	12	\N	33	2026-09-16 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
723	117	13	Getting cover for a swap is on us, and the form still needs a manager signature.	\N	2026-09-16 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
724	118	10	\N	28	2026-09-16 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
725	118	11	\N	32	2026-09-16 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
726	118	12	\N	33	2026-09-16 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
727	118	13	My supervisor rarely checks in, so problems stay unresolved for weeks.	\N	2026-09-16 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
728	119	10	\N	30	2026-09-17 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
729	119	11	\N	32	2026-09-17 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
730	119	12	\N	33	2026-09-17 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
731	119	12	\N	35	2026-09-17 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
732	119	13	Nobody showed me how to book leave in the HR system.	\N	2026-09-17 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
733	120	10	\N	27	2026-09-17 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
734	120	11	\N	32	2026-09-17 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
735	120	12	\N	33	2026-09-17 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
736	120	12	\N	35	2026-09-17 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
737	121	10	\N	27	2026-09-17 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
738	121	11	\N	31	2026-09-17 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
739	121	12	\N	33	2026-09-17 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
740	121	12	\N	35	2026-09-17 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
741	121	13	Our team lead can be blunt with older colleagues.	\N	2026-09-17 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
742	122	10	\N	30	2026-09-17 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
743	122	11	\N	31	2026-09-17 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
744	122	12	\N	33	2026-09-17 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
745	122	12	\N	35	2026-09-17 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
746	122	13	Good manager, good team.	\N	2026-09-17 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
747	123	10	\N	29	2026-09-18 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
748	123	11	\N	32	2026-09-18 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
749	123	12	\N	33	2026-09-18 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
750	123	12	\N	35	2026-09-18 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
751	123	13	My manager actually listens when I raise something.	\N	2026-09-18 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
752	124	10	\N	28	2026-09-18 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
753	124	11	\N	31	2026-09-18 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
754	124	12	\N	33	2026-09-18 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
755	124	12	\N	36	2026-09-18 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
756	125	10	\N	27	2026-09-18 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
757	125	11	\N	31	2026-09-18 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
758	125	12	\N	33	2026-09-18 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
759	125	12	\N	36	2026-09-18 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
760	125	13	Can someone explain the overtime rate for bank holidays? Two people gave me two different answers.	\N	2026-09-18 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
761	126	10	\N	27	2026-09-18 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
762	126	11	\N	32	2026-09-18 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
763	126	12	\N	33	2026-09-18 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
764	126	12	\N	36	2026-09-18 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
765	126	13	Swap approved within the hour. Good.	\N	2026-09-18 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
766	127	10	\N	30	2026-09-19 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
767	127	11	\N	32	2026-09-19 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
768	127	12	\N	33	2026-09-19 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
769	127	12	\N	36	2026-09-19 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
770	127	13	The canteen could open earlier for the morning shift.	\N	2026-09-19 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
771	128	10	\N	29	2026-09-19 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
772	128	11	\N	31	2026-09-19 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
773	128	12	\N	33	2026-09-19 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
774	128	12	\N	36	2026-09-19 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
775	129	10	\N	28	2026-09-19 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
776	129	11	\N	31	2026-09-19 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
777	129	12	\N	36	2026-09-19 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
778	129	13	Honestly most of this month was fine. My supervisor checks in every week and the buddy scheme is better than at my last job. The one thing that keeps dragging is overtime: I did 11 extra hours in August and my payslip shows 7. I've emailed payroll twice and both times got a polite reply and no fix.	\N	2026-09-19 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
779	130	10	\N	28	2026-09-19 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
780	130	11	\N	32	2026-09-19 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
781	130	12	\N	34	2026-09-19 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
782	130	12	\N	36	2026-09-19 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
783	131	10	\N	27	2026-09-20 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
784	131	11	\N	31	2026-09-20 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
785	131	12	\N	34	2026-09-20 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
786	131	12	\N	36	2026-09-20 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
787	132	10	\N	30	2026-09-20 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
788	132	11	\N	31	2026-09-20 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
789	132	12	\N	34	2026-09-20 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
790	132	12	\N	36	2026-09-20 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
791	133	10	\N	29	2026-09-20 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
792	133	11	\N	32	2026-09-20 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
793	133	12	\N	34	2026-09-20 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
794	133	12	\N	36	2026-09-20 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
795	134	10	\N	27	2026-09-20 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
796	134	11	\N	32	2026-09-20 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
797	134	12	\N	34	2026-09-20 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
798	134	12	\N	36	2026-09-20 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
799	134	13	Overtime on nights is always late.	\N	2026-09-20 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
800	135	10	\N	28	2026-09-21 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
801	135	11	\N	32	2026-09-21 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
802	135	12	\N	34	2026-09-21 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
803	136	10	\N	28	2026-09-21 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
804	136	11	\N	31	2026-09-21 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
805	136	12	\N	34	2026-09-21 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
806	136	13	First week was great.	\N	2026-09-21 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
807	137	10	\N	27	2026-09-21 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
808	137	11	\N	31	2026-09-21 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
809	137	12	\N	34	2026-09-21 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
810	137	13	Fine overall.	\N	2026-09-21 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
811	138	10	\N	27	2026-09-21 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
812	138	11	\N	32	2026-09-21 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
813	138	12	\N	34	2026-09-21 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
814	138	13	Night shift overtime is paid a month late.	\N	2026-09-21 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
815	139	10	\N	28	2026-09-22 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
816	139	11	\N	32	2026-09-22 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
817	139	12	\N	34	2026-09-22 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
818	139	13	Overtime on my payslip never matches what I worked.	\N	2026-09-22 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
819	140	10	\N	30	2026-09-22 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
820	140	11	\N	32	2026-09-22 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
821	140	12	\N	34	2026-09-22 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
822	140	13	Shift swap went through fine.	\N	2026-09-22 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
823	141	10	\N	29	2026-09-22 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
824	141	11	\N	31	2026-09-22 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
825	141	12	\N	34	2026-09-22 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
826	142	10	\N	28	2026-09-22 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
827	142	11	\N	31	2026-09-22 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
828	142	12	\N	34	2026-09-22 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
829	143	10	\N	27	2026-09-23 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
830	143	11	\N	32	2026-09-23 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
831	143	12	\N	34	2026-09-23 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
832	144	10	\N	27	2026-09-23 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
833	144	11	\N	31	2026-09-23 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
834	144	12	\N	34	2026-09-23 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
835	145	10	\N	30	2026-09-23 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
836	145	11	\N	31	2026-09-23 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
837	145	12	\N	34	2026-09-23 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
838	145	13	Swaps are slow when the supervisor is on leave.	\N	2026-09-23 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
839	146	10	\N	29	2026-09-23 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
840	146	11	\N	32	2026-09-23 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
841	146	12	\N	34	2026-09-23 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
842	146	13	How is overtime calculated when a shift runs past midnight?	\N	2026-09-23 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
843	147	10	\N	28	2026-09-24 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
844	147	11	\N	32	2026-09-24 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
845	148	10	\N	27	2026-09-24 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
846	148	11	\N	31	2026-09-24 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
847	148	12	\N	36	2026-09-24 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
848	148	13	I waited four days for a swap to be approved.	\N	2026-09-24 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
849	149	10	\N	27	2026-09-24 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
850	149	11	\N	31	2026-09-24 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
851	149	12	\N	36	2026-09-24 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
852	150	10	\N	30	2026-09-24 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
853	150	11	\N	32	2026-09-24 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
854	150	12	\N	35	2026-09-24 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
855	150	12	\N	36	2026-09-24 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
856	150	13	When I raised the rota problem, my manager fixed it the same day.	\N	2026-09-24 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
857	151	10	\N	28	2026-09-25 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
858	151	11	\N	31	2026-09-25 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
859	151	12	\N	35	2026-09-25 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
860	151	12	\N	36	2026-09-25 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
861	151	13	My manager says they will listen, but the same problems keep being ignored.	\N	2026-09-25 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
862	152	10	\N	28	2026-09-25 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
863	152	11	\N	31	2026-09-25 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
864	152	12	\N	35	2026-09-25 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
865	152	12	\N	36	2026-09-25 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
866	153	10	\N	27	2026-09-25 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
867	153	11	\N	31	2026-09-25 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
868	153	12	\N	36	2026-09-25 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
869	154	10	\N	29	2026-09-25 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
870	154	11	\N	32	2026-09-25 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
871	154	12	\N	35	2026-09-25 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
872	154	12	\N	36	2026-09-25 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
873	155	10	\N	27	2026-09-26 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
874	155	11	\N	32	2026-09-26 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
875	155	12	\N	36	2026-09-26 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
876	156	10	\N	30	2026-09-26 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
877	156	11	\N	31	2026-09-26 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
878	156	12	\N	36	2026-09-26 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
879	157	10	\N	29	2026-09-26 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
880	157	11	\N	31	2026-09-26 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
881	157	12	\N	36	2026-09-26 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
882	157	13	The buddy system was supposed to help, but nobody checked in after my first day.	\N	2026-09-26 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
883	158	10	\N	28	2026-09-26 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
884	158	11	\N	31	2026-09-26 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
885	159	10	\N	28	2026-09-27 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
886	159	11	\N	32	2026-09-27 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
887	159	13	My supervisor checks in every week. It helps more than I expected.	\N	2026-09-27 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
888	160	10	\N	27	2026-09-27 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
889	160	11	\N	31	2026-09-27 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
890	160	12	\N	33	2026-09-27 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
891	160	13	Payroll still has not fixed my missing overtime, despite two follow-up emails.	\N	2026-09-27 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
892	161	10	\N	27	2026-09-27 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
893	161	11	\N	31	2026-09-27 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
894	161	12	\N	33	2026-09-27 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
895	162	10	\N	30	2026-09-28 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
896	162	11	\N	31	2026-09-28 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
897	162	12	\N	33	2026-09-28 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
898	162	13	Nobody has ever explained how overtime is rounded.	\N	2026-09-28 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
899	163	10	\N	29	2026-09-28 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
900	163	11	\N	32	2026-09-28 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
901	163	12	\N	33	2026-09-28 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
902	163	13	Overtime on my payslip never matches what I worked.	\N	2026-09-28 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
903	164	10	\N	28	2026-09-28 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
904	164	11	\N	31	2026-09-28 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
905	164	12	\N	33	2026-09-28 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
906	164	13	Six of us started on the same day and there was one trainer. We spent most of Tuesday watching videos while she dealt with laptop problems. My buddy was on leave the whole first week, so I really learned the warehouse system from the people on my shift, who were kind but clearly busy.	\N	2026-09-28 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
907	165	10	\N	28	2026-09-29 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
908	165	11	\N	31	2026-09-29 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
909	165	12	\N	33	2026-09-29 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
910	166	10	\N	27	2026-09-29 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
911	166	11	\N	31	2026-09-29 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
912	166	12	\N	33	2026-09-29 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
913	167	10	\N	27	2026-09-29 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
914	167	11	\N	32	2026-09-29 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
915	167	12	\N	33	2026-09-29 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
916	167	13	Training was rushed; I learned the system from a colleague.	\N	2026-09-29 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
917	168	10	\N	30	2026-09-29 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
918	168	11	\N	31	2026-09-29 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
919	168	12	\N	33	2026-09-29 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
920	169	10	\N	27	2026-09-30 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
921	169	11	\N	31	2026-09-30 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
922	169	12	\N	33	2026-09-30 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
923	169	12	\N	36	2026-09-30 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
924	170	10	\N	29	2026-09-30 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
925	170	11	\N	31	2026-09-30 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
926	170	12	\N	33	2026-09-30 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
927	171	10	\N	28	2026-09-30 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
928	171	11	\N	31	2026-09-30 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
929	171	12	\N	33	2026-09-30 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
930	171	13	My manager is fine, but our one-to-ones keep getting cancelled.	\N	2026-09-30 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
931	172	10	\N	28	2026-09-30 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
932	172	11	\N	32	2026-09-30 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
933	172	12	\N	33	2026-09-30 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
934	172	12	\N	36	2026-09-30 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
935	173	10	\N	30	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
936	173	11	\N	31	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
937	173	12	\N	33	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
938	173	12	\N	34	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
939	173	12	\N	36	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
940	173	13	Swapping a shift still means three emails and a phone call.	\N	2026-10-01 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
941	174	10	\N	30	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
942	174	11	\N	31	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
943	174	12	\N	33	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
944	174	12	\N	34	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
945	174	12	\N	36	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
946	174	13	The welcome pack was helpful.	\N	2026-10-01 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
947	175	10	\N	29	2026-10-01 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
948	175	11	\N	32	2026-10-01 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
949	175	12	\N	33	2026-10-01 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
950	175	12	\N	34	2026-10-01 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
951	175	12	\N	36	2026-10-01 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
952	176	10	\N	28	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
953	176	11	\N	31	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
954	176	12	\N	33	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
955	176	12	\N	34	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
956	176	12	\N	36	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
957	176	13	Swaps are fine if your manager is in, slow if they are on leave.	\N	2026-10-01 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
958	177	10	\N	27	2026-10-02 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
959	177	11	\N	31	2026-10-02 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
960	177	12	\N	33	2026-10-02 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
961	177	12	\N	34	2026-10-02 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
962	177	12	\N	36	2026-10-02 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
963	178	10	\N	27	2026-10-02 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
964	178	11	\N	31	2026-10-02 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
965	178	12	\N	33	2026-10-02 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
966	178	12	\N	34	2026-10-02 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
967	178	12	\N	36	2026-10-02 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
968	179	10	\N	30	2026-10-02 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
969	179	11	\N	32	2026-10-02 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
970	179	12	\N	33	2026-10-02 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
971	179	12	\N	34	2026-10-02 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
972	179	12	\N	36	2026-10-02 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
973	180	10	\N	29	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
974	180	11	\N	31	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
975	180	12	\N	33	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
976	180	12	\N	34	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
977	180	12	\N	36	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
978	180	13	My laptop arrived on day 3.	\N	2026-10-02 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
979	181	10	\N	28	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
980	181	11	\N	31	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
981	181	12	\N	33	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
982	181	12	\N	34	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
983	181	12	\N	35	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
984	181	13	My manager actually listens when I raise something.	\N	2026-10-03 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
985	182	10	\N	27	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
986	182	11	\N	32	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
987	182	12	\N	33	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
988	182	12	\N	34	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
989	182	12	\N	35	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
990	182	13	Nobody told me where to collect my uniform or ID badge.	\N	2026-10-03 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
991	183	10	\N	27	2026-10-03 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
992	183	11	\N	31	2026-10-03 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
993	183	12	\N	33	2026-10-03 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
994	183	12	\N	34	2026-10-03 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
995	183	12	\N	35	2026-10-03 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
996	184	10	\N	28	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
997	184	11	\N	31	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
998	184	12	\N	33	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
999	184	12	\N	34	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1000	184	12	\N	35	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1001	184	12	\N	36	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1002	184	13	First week was great, but nobody showed me the HR system.	\N	2026-10-03 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1003	185	10	\N	30	2026-10-04 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1004	185	11	\N	31	2026-10-04 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1005	185	12	\N	33	2026-10-04 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1006	185	12	\N	34	2026-10-04 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1007	185	13	Night shift overtime is paid late again.	\N	2026-10-04 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1008	186	10	\N	29	2026-10-04 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1009	186	11	\N	31	2026-10-04 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1010	186	12	\N	33	2026-10-04 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1011	186	12	\N	34	2026-10-04 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1012	186	13	Induction day was well organised.	\N	2026-10-04 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1013	187	10	\N	28	2026-10-04 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1014	187	11	\N	32	2026-10-04 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1015	187	12	\N	33	2026-10-04 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1016	187	12	\N	34	2026-10-04 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1017	187	13	Started on the 28th. The buddy scheme is brilliant, my buddy Dao answered about a hundred questions.	\N	2026-10-04 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1018	188	10	\N	28	2026-10-04 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1019	188	11	\N	31	2026-10-04 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1020	188	12	\N	33	2026-10-04 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1021	188	12	\N	34	2026-10-04 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1022	188	13	Older staff get called "dinosaurs" in our team meetings. Everyone laughs, but I have stopped speaking up.	\N	2026-10-04 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1023	189	10	\N	27	2026-10-05 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1024	189	11	\N	31	2026-10-05 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1025	189	12	\N	33	2026-10-05 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1026	190	10	\N	27	2026-10-05 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1027	190	11	\N	31	2026-10-05 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1028	190	12	\N	33	2026-10-05 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1029	191	10	\N	30	2026-10-05 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1030	191	11	\N	32	2026-10-05 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1031	191	12	\N	33	2026-10-05 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1032	191	13	Overtime for nights is a month behind.	\N	2026-10-05 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1033	192	10	\N	29	2026-10-06 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1034	192	11	\N	31	2026-10-06 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1035	192	12	\N	33	2026-10-06 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1036	193	10	\N	28	2026-10-06 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1037	193	11	\N	31	2026-10-06 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1038	193	12	\N	33	2026-10-06 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1039	193	13	My supervisor checks in every week. It helps more than I expected.	\N	2026-10-06 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1040	194	10	\N	28	2026-10-06 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1041	194	11	\N	31	2026-10-06 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1042	194	12	\N	33	2026-10-06 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1043	195	10	\N	27	2026-10-06 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1044	195	11	\N	32	2026-10-06 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1045	195	12	\N	33	2026-10-06 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1046	195	12	\N	36	2026-10-06 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1047	196	10	\N	27	2026-10-07 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1048	196	11	\N	31	2026-10-07 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1049	196	12	\N	33	2026-10-07 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1050	196	12	\N	36	2026-10-07 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1051	196	13	Is there a written policy on overtime rounding anywhere?	\N	2026-10-07 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1052	197	10	\N	30	2026-10-07 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1053	197	11	\N	31	2026-10-07 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1054	197	12	\N	33	2026-10-07 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1055	197	12	\N	36	2026-10-07 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1056	197	13	One-to-ones are cancelled so often that I no longer expect support from my supervisor.	\N	2026-10-07 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1057	198	10	\N	29	2026-10-07 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1058	198	11	\N	31	2026-10-07 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1059	198	12	\N	33	2026-10-07 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1060	198	12	\N	36	2026-10-07 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1061	199	10	\N	28	2026-10-07 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1062	199	11	\N	32	2026-10-07 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1063	199	12	\N	33	2026-10-07 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1064	199	12	\N	36	2026-10-07 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1065	200	10	\N	30	2026-10-08 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1066	200	11	\N	31	2026-10-08 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1067	200	12	\N	36	2026-10-08 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1068	200	13	My team lead approved my swap within the hour this time.	\N	2026-10-08 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1069	201	10	\N	29	2026-10-08 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1070	201	11	\N	32	2026-10-08 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1071	201	12	\N	36	2026-10-08 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1072	201	13	Feedback from our team lead is personal, not about the work.	\N	2026-10-08 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1073	202	10	\N	27	2026-10-08 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1074	202	11	\N	31	2026-10-08 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1075	202	12	\N	36	2026-10-08 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1076	202	13	The buddy system made my first month much easier.	\N	2026-10-08 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1077	203	10	\N	27	2026-10-08 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1078	203	11	\N	31	2026-10-08 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1079	203	12	\N	36	2026-10-08 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1080	203	13	Payroll answers my emails, but the numbers are still wrong.	\N	2026-10-08 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1081	204	10	\N	29	2026-10-09 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1082	204	11	\N	31	2026-10-09 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1083	204	12	\N	36	2026-10-09 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1084	204	13	I raised a swap request and nobody replied for three days.	\N	2026-10-09 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1085	205	10	\N	28	2026-10-09 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1086	205	11	\N	31	2026-10-09 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1087	205	12	\N	36	2026-10-09 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1088	206	10	\N	27	2026-10-09 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1089	206	11	\N	31	2026-10-09 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1090	206	13	Training was rushed but my buddy filled the gaps.	\N	2026-10-09 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1091	207	10	\N	27	2026-10-09 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1092	207	11	\N	32	2026-10-09 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1093	208	10	\N	30	2026-10-10 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1094	208	11	\N	31	2026-10-10 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1095	209	10	\N	29	2026-10-10 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
1096	209	11	\N	31	2026-10-10 16:14:00+00	2026-12-18 14:20:52.718851+00	\N
1097	210	10	\N	28	2026-10-10 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
1098	210	11	\N	31	2026-10-10 17:07:00+00	2026-12-18 14:20:52.718851+00	\N
1099	211	10	\N	28	2026-10-10 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
1100	211	11	\N	32	2026-10-10 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
1101	211	12	\N	35	2026-10-10 18:00:00+00	2026-12-18 14:20:52.718851+00	\N
1102	212	10	\N	27	2026-10-11 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
1103	212	11	\N	31	2026-10-11 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
1104	212	12	\N	35	2026-10-11 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
1105	212	13	Getting a swap approved takes days if my supervisor is away.	\N	2026-10-11 09:53:00+00	2026-12-18 14:20:52.718851+00	\N
1106	213	10	\N	27	2026-10-11 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
1107	213	11	\N	31	2026-10-11 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
1108	213	12	\N	35	2026-10-11 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
1109	213	13	No comments.	\N	2026-10-11 10:46:00+00	2026-12-18 14:20:52.718851+00	\N
1110	214	10	\N	30	2026-10-11 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
1111	214	11	\N	31	2026-10-11 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
1112	214	12	\N	35	2026-10-11 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
1113	214	13	My manager fixed my rota the same day I asked. Really appreciated.	\N	2026-10-11 11:39:00+00	2026-12-18 14:20:52.718851+00	\N
1114	215	10	\N	29	2026-10-11 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
1115	215	11	\N	32	2026-10-11 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
1116	215	12	\N	34	2026-10-11 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
1117	215	13	Overtime pay is still wrong. I've stopped volunteering for extra shifts.	\N	2026-10-11 12:32:00+00	2026-12-18 14:20:52.718851+00	\N
1118	216	10	\N	28	2026-10-12 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
1119	216	11	\N	32	2026-10-12 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
1120	216	12	\N	34	2026-10-12 13:25:00+00	2026-12-18 14:20:52.718851+00	\N
1121	217	10	\N	28	2026-10-12 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
1122	217	11	\N	31	2026-10-12 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
1123	217	12	\N	34	2026-10-12 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
1124	217	13	I avoid asking our team lead questions now.	\N	2026-10-12 14:18:00+00	2026-12-18 14:20:52.718851+00	\N
1125	218	10	\N	27	2026-10-12 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
1126	218	11	\N	31	2026-10-12 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
1127	218	12	\N	34	2026-10-12 15:11:00+00	2026-12-18 14:20:52.718851+00	\N
1128	219	10	\N	28	2026-10-13 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
1129	219	11	\N	31	2026-10-13 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
1130	219	12	\N	34	2026-10-13 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
1131	219	12	\N	36	2026-10-13 09:43:00+00	2026-12-18 14:20:52.718851+00	\N
1132	220	10	\N	27	2026-10-13 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
1133	220	11	\N	32	2026-10-13 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
1134	220	12	\N	34	2026-10-13 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
1135	220	12	\N	36	2026-10-13 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
1136	220	13	Night shift overtime is paid a month late.	\N	2026-10-13 16:04:00+00	2026-12-18 14:20:52.718851+00	\N
1137	221	10	\N	30	2026-10-13 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
1138	221	11	\N	32	2026-10-13 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
1139	221	12	\N	34	2026-10-13 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
1140	221	12	\N	36	2026-10-13 17:57:00+00	2026-12-18 14:20:52.718851+00	\N
1141	222	10	\N	29	2026-10-13 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
1142	222	11	\N	31	2026-10-13 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
1143	222	12	\N	34	2026-10-13 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
1144	222	12	\N	36	2026-10-13 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
1145	222	13	First week was great, but nobody showed me the HR system.	\N	2026-10-13 18:50:00+00	2026-12-18 14:20:52.718851+00	\N
1146	223	10	\N	28	2026-10-14 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
1147	223	11	\N	32	2026-10-14 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
1148	223	12	\N	34	2026-10-14 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
1149	223	12	\N	36	2026-10-14 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
1150	223	13	My manager is hard to reach on night shifts.	\N	2026-10-14 10:36:00+00	2026-12-18 14:20:52.718851+00	\N
1151	224	10	\N	27	2026-10-14 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
1152	224	11	\N	32	2026-10-14 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
1153	224	12	\N	34	2026-10-14 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
1154	224	12	\N	36	2026-10-14 11:29:00+00	2026-12-18 14:20:52.718851+00	\N
1155	225	10	\N	27	2026-10-14 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
1156	225	11	\N	31	2026-10-14 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
1157	225	12	\N	34	2026-10-14 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
1158	225	12	\N	36	2026-10-14 12:22:00+00	2026-12-18 14:20:52.718851+00	\N
1159	226	10	\N	30	2026-10-14 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
1160	226	11	\N	31	2026-10-14 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
1161	226	12	\N	34	2026-10-14 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
1162	226	12	\N	36	2026-10-14 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
1163	226	13	Overtime on my payslip never matches what I worked.	\N	2026-10-14 13:15:00+00	2026-12-18 14:20:52.718851+00	\N
1164	227	10	\N	29	2026-10-15 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
1165	227	11	\N	32	2026-10-15 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
1166	227	12	\N	34	2026-10-15 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
1167	227	12	\N	36	2026-10-15 14:08:00+00	2026-12-18 14:20:52.718851+00	\N
1168	228	10	\N	28	2026-10-15 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
1169	228	11	\N	32	2026-10-15 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
1170	228	12	\N	34	2026-10-15 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
1171	228	12	\N	36	2026-10-15 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
1172	228	13	Who do I ask about overtime that was never paid?	\N	2026-10-15 15:01:00+00	2026-12-18 14:20:52.718851+00	\N
1173	229	10	\N	27	2026-10-15 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
1174	229	11	\N	31	2026-10-15 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
1175	229	12	\N	34	2026-10-15 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
1176	229	12	\N	36	2026-10-15 16:54:00+00	2026-12-18 14:20:52.718851+00	\N
1177	230	10	\N	27	2026-10-15 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
1178	230	11	\N	31	2026-10-15 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
1179	230	12	\N	34	2026-10-15 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
1180	230	13	My supervisor checks in every week. It helps more than I expected.	\N	2026-10-15 17:47:00+00	2026-12-18 14:20:52.718851+00	\N
1181	231	10	\N	29	2026-10-16 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
1182	231	11	\N	32	2026-10-16 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
1183	231	12	\N	33	2026-10-16 09:33:00+00	2026-12-18 14:20:52.718851+00	\N
1184	232	10	\N	28	2026-10-16 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
1185	232	11	\N	31	2026-10-16 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
1186	232	12	\N	33	2026-10-16 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
1187	232	13	Swaps are okay at the moment.	\N	2026-10-16 10:26:00+00	2026-12-18 14:20:52.718851+00	\N
1188	233	10	\N	28	2026-10-16 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
1189	233	11	\N	31	2026-10-16 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
1190	233	12	\N	33	2026-10-16 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
1191	233	13	Payroll keeps saying it will be fixed next month.	\N	2026-10-16 11:19:00+00	2026-12-18 14:20:52.718851+00	\N
1192	234	10	\N	30	2026-10-16 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
1193	234	11	\N	32	2026-10-16 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
1194	234	12	\N	33	2026-10-16 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
1195	234	12	\N	34	2026-10-16 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
1196	234	13	My manager actually listens when I raise something.	\N	2026-10-16 18:40:00+00	2026-12-18 14:20:52.718851+00	\N
1197	235	10	\N	27	2026-10-17 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
1198	235	11	\N	32	2026-10-17 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
1199	235	12	\N	33	2026-10-17 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
1200	235	13	Is the swap form changing? I heard something about two signatures.	\N	2026-10-17 12:12:00+00	2026-12-18 14:20:52.718851+00	\N
1201	236	10	\N	27	2026-10-17 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
1202	236	11	\N	32	2026-10-17 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
1203	236	12	\N	33	2026-10-17 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
1204	236	13	Swapping a shift still means three emails and a phone call.	\N	2026-10-17 13:05:00+00	2026-12-18 14:20:52.718851+00	\N
1205	237	10	\N	30	2026-10-17 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
1206	237	11	\N	31	2026-10-17 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
1207	237	12	\N	33	2026-10-17 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
1208	237	13	Swap went through the same day. Easy.	\N	2026-10-17 14:58:00+00	2026-12-18 14:20:52.718851+00	\N
1209	238	10	\N	29	2026-10-17 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
1210	238	11	\N	31	2026-10-17 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
1211	238	12	\N	33	2026-10-17 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
1212	239	10	\N	28	2026-10-18 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
1213	239	11	\N	32	2026-10-18 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
1214	239	12	\N	33	2026-10-18 16:44:00+00	2026-12-18 14:20:52.718851+00	\N
1215	240	10	\N	28	2026-10-18 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
1216	240	11	\N	32	2026-10-18 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
1217	240	12	\N	33	2026-10-18 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
1218	240	13	September overtime is missing from my payslip completely.	\N	2026-10-18 17:37:00+00	2026-12-18 14:20:52.718851+00	\N
1219	241	10	\N	27	2026-10-18 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1220	241	11	\N	31	2026-10-18 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1221	241	12	\N	33	2026-10-18 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1222	241	13	My buddy was really helpful.	\N	2026-10-18 18:30:00+00	2026-12-18 14:20:52.718851+00	\N
1223	242	10	\N	27	2026-10-19 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
1224	242	11	\N	31	2026-10-19 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
1225	242	12	\N	33	2026-10-19 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
1226	242	12	\N	35	2026-10-19 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
1227	242	13	The new swap process needs both supervisors to sign off, and on nights one of them is always off. I asked to swap my Thursday on the 12th and it was approved on the 21st, two days after the shift had already happened. I worked it anyway, sick, because I couldn't risk an absence on my record.	\N	2026-10-19 09:23:00+00	2026-12-18 14:20:52.718851+00	\N
1228	243	10	\N	30	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1229	243	11	\N	32	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1230	243	12	\N	33	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1231	243	12	\N	35	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1232	243	12	\N	36	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1233	243	13	Parking at the new site is impossible after 7am.	\N	2026-10-19 10:16:00+00	2026-12-18 14:20:52.718851+00	\N
1234	244	10	\N	29	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1235	244	11	\N	32	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1236	244	12	\N	33	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1237	244	12	\N	35	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1238	244	12	\N	36	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1239	244	13	Got the back pay for September's overtime. Took a while but it's sorted.	\N	2026-10-19 11:09:00+00	2026-12-18 14:20:52.718851+00	\N
1240	245	10	\N	28	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1241	245	11	\N	31	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1242	245	12	\N	33	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1243	245	12	\N	35	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1244	245	12	\N	36	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1245	245	13	Onboarding for the new site was clear and quick.	\N	2026-10-20 12:02:00+00	2026-12-18 14:20:52.718851+00	\N
1246	246	10	\N	28	2026-10-20 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1247	246	11	\N	31	2026-10-20 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1248	246	12	\N	33	2026-10-20 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1249	246	12	\N	36	2026-10-20 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1250	246	13	My manager is fine, but our one-to-ones keep getting cancelled.	\N	2026-10-20 13:55:00+00	2026-12-18 14:20:52.718851+00	\N
1251	247	10	\N	27	2026-10-20 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1252	247	11	\N	32	2026-10-20 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1253	247	12	\N	33	2026-10-20 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1254	247	12	\N	36	2026-10-20 14:48:00+00	2026-12-18 14:20:52.718851+00	\N
1255	248	10	\N	27	2026-10-20 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1256	248	11	\N	32	2026-10-20 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1257	248	12	\N	33	2026-10-20 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1258	248	12	\N	36	2026-10-20 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1259	248	13	Still waiting on overtime from August.	\N	2026-10-20 15:41:00+00	2026-12-18 14:20:52.718851+00	\N
1260	249	10	\N	28	2026-10-21 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1261	249	11	\N	32	2026-10-21 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1262	249	12	\N	33	2026-10-21 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1263	249	12	\N	36	2026-10-21 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1264	249	13	Shift swaps take far too long now. Please go back to the old form.	\N	2026-10-21 09:13:00+00	2026-12-18 14:20:52.718851+00	\N
1265	250	10	\N	30	2026-10-21 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1266	250	11	\N	31	2026-10-21 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1267	250	12	\N	33	2026-10-21 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1268	250	12	\N	36	2026-10-21 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1269	250	13	I waited four days for a swap to be approved. Parking is fine after 10, but the morning shift has nowhere to go.	\N	2026-10-21 16:34:00+00	2026-12-18 14:20:52.718851+00	\N
1270	251	10	\N	29	2026-10-21 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1271	251	11	\N	31	2026-10-21 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1272	251	12	\N	33	2026-10-21 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1273	251	12	\N	36	2026-10-21 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1274	251	13	Swaps are broken now.	\N	2026-10-21 17:27:00+00	2026-12-18 14:20:52.718851+00	\N
1275	252	10	\N	28	2026-10-21 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1276	252	11	\N	32	2026-10-21 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1277	252	12	\N	33	2026-10-21 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1278	252	12	\N	36	2026-10-21 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1279	252	13	Who approves swaps when both supervisors are on leave? Nobody, apparently.	\N	2026-10-21 18:20:00+00	2026-12-18 14:20:52.718851+00	\N
1280	253	10	\N	27	2026-10-22 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1281	253	11	\N	31	2026-10-22 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1282	253	12	\N	33	2026-10-22 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1283	253	13	Overtime was paid on time this month, first time since I started.	\N	2026-10-22 10:06:00+00	2026-12-18 14:20:52.718851+00	\N
1284	254	10	\N	30	2026-10-22 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1285	254	11	\N	31	2026-10-22 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1286	254	12	\N	33	2026-10-22 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1287	254	13	Moved to the new site on Monday. The building is lovely but there is nowhere to park, and the bus from the station only runs every 40 minutes, so I was late twice this week through no fault of my own. Could we get a shuttle or reserved spaces for shift workers?	\N	2026-10-22 11:59:00+00	2026-12-18 14:20:52.718851+00	\N
1288	255	10	\N	30	2026-10-22 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1289	255	11	\N	32	2026-10-22 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1290	255	12	\N	33	2026-10-22 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1291	255	13	My manager actually listens when I raise something.	\N	2026-10-22 12:52:00+00	2026-12-18 14:20:52.718851+00	\N
1292	256	10	\N	29	2026-10-22 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1293	256	11	\N	32	2026-10-22 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1294	256	12	\N	33	2026-10-22 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1295	256	13	Nobody showed me the HR system, again.	\N	2026-10-22 13:45:00+00	2026-12-18 14:20:52.718851+00	\N
1296	257	10	\N	28	2026-10-23 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1297	257	11	\N	31	2026-10-23 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1298	257	12	\N	33	2026-10-23 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1299	257	13	I gave up asking for swaps and just work sick now.	\N	2026-10-23 14:38:00+00	2026-12-18 14:20:52.718851+00	\N
1300	258	10	\N	27	2026-10-23 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1301	258	11	\N	31	2026-10-23 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1302	258	12	\N	33	2026-10-23 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1303	258	12	\N	34	2026-10-23 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1304	258	13	The new overtime breakdown on the payslip finally makes sense.	\N	2026-10-23 15:31:00+00	2026-12-18 14:20:52.718851+00	\N
1305	259	10	\N	27	2026-10-23 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1306	259	11	\N	32	2026-10-23 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1307	259	12	\N	33	2026-10-23 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1308	259	12	\N	34	2026-10-23 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1309	259	13	Are permits for the new site car park going to be first come, first served?	\N	2026-10-23 16:24:00+00	2026-12-18 14:20:52.718851+00	\N
1310	260	10	\N	30	2026-10-23 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1311	260	11	\N	32	2026-10-23 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1312	260	12	\N	33	2026-10-23 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1313	260	12	\N	34	2026-10-23 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1314	260	13	Three of us had swaps rejected this week with no reason given.	\N	2026-10-23 17:17:00+00	2026-12-18 14:20:52.718851+00	\N
1315	261	10	\N	28	2026-10-24 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1316	261	11	\N	31	2026-10-24 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1317	261	12	\N	33	2026-10-24 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1318	261	12	\N	34	2026-10-24 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1319	261	13	Since the new two-signature rule, a swap takes a week. It used to take a day.	\N	2026-10-24 09:03:00+00	2026-12-18 14:20:52.718851+00	\N
1320	262	10	\N	28	2026-10-24 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1321	262	11	\N	31	2026-10-24 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1322	262	12	\N	33	2026-10-24 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1323	262	12	\N	34	2026-10-24 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1324	262	13	I park on the street and walk 15 minutes in the dark after a night shift. It doesn't feel safe.	\N	2026-10-24 10:56:00+00	2026-12-18 14:20:52.718851+00	\N
1325	263	10	\N	27	2026-10-24 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1326	263	11	\N	32	2026-10-24 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1327	263	12	\N	33	2026-10-24 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1328	263	12	\N	34	2026-10-24 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1329	263	13	Swap requests sat in the inbox all week.	\N	2026-10-24 11:49:00+00	2026-12-18 14:20:52.718851+00	\N
1330	264	10	\N	29	2026-10-24 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1331	264	11	\N	31	2026-10-24 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1332	264	12	\N	33	2026-10-24 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1333	264	12	\N	34	2026-10-24 18:10:00+00	2026-12-18 14:20:52.718851+00	\N
1334	265	10	\N	27	2026-10-25 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1335	265	11	\N	31	2026-10-25 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1336	265	12	\N	33	2026-10-25 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1337	265	12	\N	34	2026-10-25 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1338	265	13	There are 40 spaces for 120 people on the morning shift at the new site.	\N	2026-10-25 12:42:00+00	2026-12-18 14:20:52.718851+00	\N
1339	266	10	\N	30	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1340	266	11	\N	31	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1341	266	12	\N	33	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1342	266	12	\N	34	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1343	266	12	\N	36	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1344	266	13	Is there a way to see where my swap request is in the queue?	\N	2026-10-25 13:35:00+00	2026-12-18 14:20:52.718851+00	\N
1345	267	10	\N	29	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1346	267	11	\N	31	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1347	267	12	\N	33	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1348	267	12	\N	34	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1349	267	12	\N	36	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1350	267	13	He says people over 50 should just retire instead of asking for training. I'm 54 and I asked for training last week. I don't know who I'm supposed to report this to when the person saying it is my team lead.	\N	2026-10-25 14:28:00+00	2026-12-18 14:20:52.718851+00	\N
1351	268	10	\N	28	2026-10-25 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1352	268	11	\N	32	2026-10-25 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1353	268	12	\N	33	2026-10-25 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1354	268	12	\N	34	2026-10-25 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1355	268	12	\N	36	2026-10-25 15:21:00+00	2026-12-18 14:20:52.718851+00	\N
1356	269	10	\N	28	2026-10-25 19:15:00+00	2026-12-18 14:20:52.718851+00	\N
1357	269	11	\N	31	2026-10-25 19:15:00+00	2026-12-18 14:20:52.718851+00	\N
1358	269	12	\N	33	2026-10-25 19:15:00+00	2026-12-18 14:20:52.718851+00	\N
1359	269	12	\N	34	2026-10-25 19:15:00+00	2026-12-18 14:20:52.718851+00	\N
1360	269	12	\N	36	2026-10-25 19:15:00+00	2026-12-18 14:20:52.718851+00	\N
1361	270	10	\N	27	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1362	270	11	\N	31	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1363	270	12	\N	33	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1364	270	12	\N	34	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1365	270	12	\N	36	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1366	270	13	Payroll fixed my missing overtime the same week. Thank you!	\N	2026-10-25 20:15:00+00	2026-12-18 14:20:52.718851+00	\N
1367	271	10	\N	27	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
1368	271	11	\N	31	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
1369	271	12	\N	33	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
1370	271	12	\N	34	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
1371	271	12	\N	36	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
1372	271	13	My supervisor checks in every week, even after the move.	\N	2026-10-25 21:15:00+00	2026-12-18 14:20:52.718851+00	\N
\.


--
-- Data for Name: canonical_topics; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.canonical_topics (id, form_id, canonical_name, canonical_summary, representative_keywords, centroid_vector, topic_size, created_at, updated_at) FROM stdin;
2	2	Curriculum & Course Content	Feedback about course relevance, difficulty progression, outdated material, and overlap between related subjects.	curriculum, outdated courses, projects, industry, electives	\N	34	2026-08-20 14:20:52.395+00	2026-12-18 14:20:52.651551+00
3	2	Communication & Coordination	Feedback about the platforms and responsiveness used for sharing assignments, announcements, and staff communication.	LINE, Microsoft Teams, staff response, announcements	\N	6	2026-08-20 14:20:52.398+00	2026-12-18 14:20:52.652293+00
4	2	Campus Facilities & Equipment	Feedback about classroom buildings, furniture, air conditioning, and co-working spaces.	CB building, LX building, chairs, air conditioning, monitors	\N	20	2026-08-20 14:20:52.401+00	2026-12-18 14:20:52.652913+00
5	2	IT Infrastructure & Network	Feedback about internet speed, WiFi reliability, and computer lab performance.	internet speed, WiFi, lab computers, SIT-Secure	\N	7	2026-08-20 14:20:52.403+00	2026-12-18 14:20:52.653509+00
6	2	Study Spaces & Availability	Feedback about how many study/quiet rooms exist and how hard they are to book.	study rooms, booking, quiet space, exam period	\N	11	2026-08-20 14:20:52.404+00	2026-12-18 14:20:52.654088+00
7	2	Food & Cafeteria	Feedback about cafeteria variety, price, queue times, and opening hours.	cafeteria, food options, price, queue	\N	4	2026-08-20 14:20:52.406+00	2026-12-18 14:20:52.65465+00
\.


--
-- Data for Name: field_options; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.field_options (id, field_id, option_label, option_value, option_order, created_at, updated_at, deleted_at) FROM stdin;
1	2	Computer Science	Computer Science	1	2026-10-19 14:20:52.408+00	2026-12-18 14:20:52.407805+00	\N
2	2	Information Technology	Information Technology	2	2026-10-19 14:20:52.409+00	2026-12-18 14:20:52.408724+00	\N
3	2	Data Science	Data Science	3	2026-10-19 14:20:52.409+00	2026-12-18 14:20:52.409525+00	\N
4	2	International Program	International Program	4	2026-10-19 14:20:52.41+00	2026-12-18 14:20:52.410256+00	\N
5	3	Year 1	Year 1	1	2026-10-19 14:20:52.412+00	2026-12-18 14:20:52.411961+00	\N
6	3	Year 2	Year 2	2	2026-10-19 14:20:52.413+00	2026-12-18 14:20:52.412799+00	\N
7	3	Year 3	Year 3	3	2026-10-19 14:20:52.413+00	2026-12-18 14:20:52.413551+00	\N
8	3	Year 4	Year 4	4	2026-10-19 14:20:52.414+00	2026-12-18 14:20:52.414255+00	\N
9	4	Male	Male	1	2026-10-19 14:20:52.416+00	2026-12-18 14:20:52.416244+00	\N
10	4	Female	Female	2	2026-10-19 14:20:52.417+00	2026-12-18 14:20:52.417123+00	\N
11	4	Prefer not to say	Prefer not to say	3	2026-10-19 14:20:52.418+00	2026-12-18 14:20:52.417883+00	\N
12	5	18–20	18–20	1	2026-10-19 14:20:52.419+00	2026-12-18 14:20:52.419401+00	\N
13	5	21–23	21–23	2	2026-10-19 14:20:52.42+00	2026-12-18 14:20:52.420416+00	\N
14	5	24–26	24–26	3	2026-10-19 14:20:52.421+00	2026-12-18 14:20:52.421085+00	\N
15	5	27 or older	27 or older	4	2026-10-19 14:20:52.422+00	2026-12-18 14:20:52.421719+00	\N
16	6	Very dissatisfied	Very dissatisfied	1	2026-10-19 14:20:52.423+00	2026-12-18 14:20:52.423106+00	\N
17	6	Dissatisfied	Dissatisfied	2	2026-10-19 14:20:52.424+00	2026-12-18 14:20:52.423777+00	\N
18	6	Neutral	Neutral	3	2026-10-19 14:20:52.424+00	2026-12-18 14:20:52.424437+00	\N
19	6	Satisfied	Satisfied	4	2026-10-19 14:20:52.425+00	2026-12-18 14:20:52.425077+00	\N
20	6	Very satisfied	Very satisfied	5	2026-10-19 14:20:52.426+00	2026-12-18 14:20:52.425758+00	\N
21	7	Library	Library	1	2026-10-19 14:20:52.427+00	2026-12-18 14:20:52.427234+00	\N
22	7	Co-working space	Co-working space	2	2026-10-19 14:20:52.428+00	2026-12-18 14:20:52.428039+00	\N
23	7	Computer labs	Computer labs	3	2026-10-19 14:20:52.429+00	2026-12-18 14:20:52.428719+00	\N
24	7	Cafeteria	Cafeteria	4	2026-10-19 14:20:52.429+00	2026-12-18 14:20:52.429402+00	\N
25	7	Study rooms	Study rooms	5	2026-10-19 14:20:52.43+00	2026-12-18 14:20:52.430153+00	\N
26	7	Gym	Gym	6	2026-10-19 14:20:52.431+00	2026-12-18 14:20:52.430826+00	\N
27	10	Warehouse	Warehouse	1	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
28	10	Customer service	Customer service	2	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
29	10	Finance	Finance	3	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
30	10	Operations	Operations	4	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
31	11	Day	Day	1	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
32	11	Night	Night	2	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
33	12	Shift swap form	Shift swap form	1	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
34	12	Payroll helpdesk	Payroll helpdesk	2	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
35	12	Buddy scheme	Buddy scheme	3	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
36	12	Staff car park	Staff car park	4	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
\.


--
-- Data for Name: folders; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.folders (id, admin_id, parent_folder_id, folder_name, folder_description, sort_order, created_at, updated_at) FROM stdin;
1	2	\N	SIT Focus Group	Annual SIT student focus group feedback	0	2026-06-01 14:20:52.382+00	2026-06-01 14:20:52.382+00
\.


--
-- Data for Name: form_allowed_users; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.form_allowed_users (id, form_id, user_id, email, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: form_collaborators; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.form_collaborators (id, form_id, user_id, email, role, invited_by, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: form_fields; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.form_fields (id, form_id, field_label, field_type, section, analyze_with_ai, allow_other, is_required, field_order, created_at, updated_at, deleted_at) FROM stdin;
2	2	Program of study	radio	demographic	f	f	t	1	2026-10-19 14:20:52.407+00	2026-10-19 14:20:52.407+00	\N
3	2	Year of study	radio	demographic	f	f	t	2	2026-10-19 14:20:52.411+00	2026-10-19 14:20:52.411+00	\N
4	2	Gender	radio	demographic	f	f	t	3	2026-10-19 14:20:52.415+00	2026-10-19 14:20:52.415+00	\N
5	2	Age group	radio	demographic	f	f	t	4	2026-10-19 14:20:52.419+00	2026-10-19 14:20:52.419+00	\N
6	2	Overall, how satisfied are you with SIT this semester?	radio	feedback	f	f	f	5	2026-10-19 14:20:52.422+00	2026-10-19 14:20:52.422+00	\N
7	2	Which campus facilities do you use regularly?	checkbox	feedback	f	f	f	6	2026-10-19 14:20:52.426+00	2026-10-19 14:20:52.426+00	\N
8	2	What do you think about the current curriculum?	textarea	feedback	t	f	f	7	2026-10-19 14:20:52.432+00	2026-10-19 14:20:52.432+00	\N
9	2	What would you like to share about campus facilities?	textarea	feedback	t	f	f	8	2026-10-19 14:20:52.432+00	2026-10-19 14:20:52.432+00	\N
10	3	Department	radio	demographic	f	f	t	1	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
11	3	Shift pattern	radio	demographic	f	f	t	2	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
12	3	Which of these did you use this month?	checkbox	feedback	f	f	f	3	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
13	3	Anything else you'd like to tell us?	textarea	feedback	t	f	f	4	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	\N
\.


--
-- Data for Name: form_opens; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.form_opens (user_id, form_id, opened_at) FROM stdin;
\.


--
-- Data for Name: forms; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.forms (id, admin_id, folder_id, organization_id, form_title, form_description, cover_image_url, status, accepting_responses, published_at, public_token, access_type, record_name, one_response_per_person, sort_order, start_date, end_date, created_at, updated_at, url_id, show_names_to_viewers) FROM stdin;
2	2	1	1	SIT Student Experience Survey 2026	How is your experience at SIT this semester?	\N	active	t	2026-10-19 14:20:52.39+00	62648f7f-b2d7-4109-91b5-a6296824d595	organization	f	t	10	2026-10-19 14:20:52.39+00	2027-01-17 14:20:52.39+00	2026-10-17 14:20:52.39+00	2026-12-18 14:20:52.39+00	c650a8c0-4b31-4c0c-9341-ecfa8e7c67af	f
3	3	\N	\N	Staff pulse survey	Tell us how this month went. Your answers help HR decide what to fix first.	\N	active	f	2026-09-01 15:51:00+00	e5ad17dc-51ab-48df-bbf6-07422134d1a4	public	t	f	0	2026-09-01 15:51:00+00	\N	2026-09-01 15:51:00+00	2026-12-18 14:20:52.718851+00	6af94884-2211-4325-9772-f28dd14417dd	f
\.


--
-- Data for Name: organizations; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.organizations (id, organization_name, organization_domain, created_at, updated_at) FROM stdin;
1	King Mongkut's University of Technology Thonburi - SIT	sit.kmutt.ac.th	2026-06-01 14:20:52.314+00	2026-12-18 14:20:52.314571+00
\.


--
-- Data for Name: points; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.points (id, answer_id, canonical_topic_id, point_text, embedding, sentiment_label, assignment_confidence, processing_status, created_at, updated_at, violation_status, violation_reviewed_by, violation_reviewed_at, violation_type, violation_reviewed_status) FROM stdin;
2	10	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.98069066	assigned	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.443285+00	none	\N	\N	\N	\N
3	18	4	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	negative	0.9414025	assigned	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.447227+00	none	\N	\N	\N	\N
4	26	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.92854226	assigned	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.450662+00	none	\N	\N	\N	\N
5	27	5	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	negative	0.7680207	assigned	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.452324+00	none	\N	\N	\N	\N
6	35	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.87648565	assigned	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.455345+00	none	\N	\N	\N	\N
7	42	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.78321844	assigned	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.458634+00	none	\N	\N	\N	\N
8	43	4	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	positive	0.93961924	assigned	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.460113+00	none	\N	\N	\N	\N
9	50	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.865212	assigned	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.463348+00	none	\N	\N	\N	\N
10	51	4	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	positive	0.92589265	assigned	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.46476+00	none	\N	\N	\N	\N
11	60	2	Honestly the curriculum is fine, I just wish there were more project-based courses earlier on.	\N	neutral	0.92790246	assigned	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.468393+00	none	\N	\N	\N	\N
12	69	2	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	negative	0.83880764	assigned	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.471493+00	none	\N	\N	\N	\N
13	70	4	Please add monitors to the common rooms so we can actually pair-program there.	\N	neutral	0.8301318	assigned	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.472826+00	none	\N	\N	\N	\N
14	80	2	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	negative	0.88021135	assigned	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.47581+00	none	\N	\N	\N	\N
15	81	6	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	positive	0.90170074	assigned	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.477269+00	none	\N	\N	\N	\N
16	88	4	Air conditioning in the main lecture hall is way too cold, everyone brings a jacket. In LX it's the opposite.	\N	negative	0.91372323	assigned	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.480485+00	none	\N	\N	\N	\N
17	98	2	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	negative	0.78207636	assigned	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.484289+00	none	\N	\N	\N	\N
18	99	5	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	negative	0.94468224	assigned	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.48563+00	none	\N	\N	\N	\N
19	109	2	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	positive	0.74273586	assigned	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.488942+00	none	\N	\N	\N	\N
20	110	7	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	positive	0.91160554	assigned	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.490345+00	none	\N	\N	\N	\N
21	119	2	Honestly the curriculum is fine, I just wish there were more project-based courses earlier on.	\N	neutral	0.74293727	assigned	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.493431+00	none	\N	\N	\N	\N
22	120	7	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	positive	0.9368965	assigned	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.494771+00	none	\N	\N	\N	\N
23	128	2	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	negative	0.80179524	assigned	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.497589+00	none	\N	\N	\N	\N
24	129	4	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	negative	0.9176494	assigned	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.498894+00	none	\N	\N	\N	\N
25	137	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.9223938	assigned	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.502258+00	none	\N	\N	\N	\N
26	138	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.89438915	assigned	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.503655+00	none	\N	\N	\N	\N
27	145	2	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	negative	0.7107445	assigned	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.507024+00	none	\N	\N	\N	\N
28	146	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.80451065	assigned	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.508402+00	none	\N	\N	\N	\N
29	155	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.7989616	assigned	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.511308+00	none	\N	\N	\N	\N
30	162	2	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	positive	0.719883	assigned	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.514122+00	none	\N	\N	\N	\N
31	163	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.8967842	assigned	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.515468+00	none	\N	\N	\N	\N
32	173	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.96031713	assigned	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.518589+00	none	\N	\N	\N	\N
33	174	4	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	positive	0.7040509	assigned	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.519952+00	none	\N	\N	\N	\N
34	189	4	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	negative	0.70046604	assigned	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.524815+00	none	\N	\N	\N	\N
35	197	4	Air conditioning in the main lecture hall is way too cold, everyone brings a jacket. In LX it's the opposite.	\N	negative	0.80584514	assigned	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.527818+00	none	\N	\N	\N	\N
36	206	4	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	neutral	0.75235724	assigned	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.530806+00	none	\N	\N	\N	\N
37	216	4	The LX building is a big improvement over CB — better chairs, more plugs, cleaner. I wish more classes were held there.	\N	positive	0.778812	assigned	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.533805+00	none	\N	\N	\N	\N
38	224	2	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	negative	0.75627846	assigned	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.536861+00	none	\N	\N	\N	\N
39	225	4	Please add monitors to the common rooms so we can actually pair-program there.	\N	neutral	0.741734	assigned	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.53828+00	none	\N	\N	\N	\N
40	232	4	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	negative	0.72572994	assigned	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.542291+00	none	\N	\N	\N	\N
41	240	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.7420124	assigned	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.54522+00	none	\N	\N	\N	\N
42	241	7	Cafeteria queues at lunch are 15+ minutes and it closes too early for evening classes.	\N	negative	0.7649831	assigned	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.546566+00	none	\N	\N	\N	\N
43	250	2	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	negative	0.826057	assigned	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.549841+00	none	\N	\N	\N	\N
44	251	5	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	negative	0.7123344	assigned	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.551184+00	none	\N	\N	\N	\N
45	261	2	Group projects are great and the capstone prepared me well for my internship. Keep those.	\N	positive	0.9868211	assigned	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.553987+00	none	\N	\N	\N	\N
46	268	2	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	neutral	0.7118335	assigned	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.556729+00	none	\N	\N	\N	\N
47	269	5	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	negative	0.7432452	assigned	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.558536+00	none	\N	\N	\N	\N
48	279	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.9399453	assigned	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.56155+00	none	\N	\N	\N	\N
49	289	2	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	negative	0.71404636	assigned	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.564392+00	none	\N	\N	\N	\N
50	290	5	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	negative	0.7516371	assigned	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.565688+00	none	\N	\N	\N	\N
51	299	2	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	negative	0.96475106	assigned	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.56866+00	none	\N	\N	\N	\N
52	300	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.82818425	assigned	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.569969+00	none	\N	\N	\N	\N
53	307	2	The core courses feel outdated compared to what the industry actually uses. I'd love the department to rebuild the syllabus with input from recent alumni working in the field, because a lot of what we spend weeks on in class gets replaced by a single afternoon of onboarding at a real job.	\N	negative	0.9144974	assigned	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.573747+00	none	\N	\N	\N	\N
54	308	7	Cafeteria food options have improved a lot this semester and the new vegetarian station is good.	\N	positive	0.70924234	assigned	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.575066+00	none	\N	\N	\N	\N
55	315	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.83118194	assigned	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.577932+00	none	\N	\N	\N	\N
56	316	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.7897186	assigned	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.579686+00	none	\N	\N	\N	\N
57	323	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.7535802	assigned	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.583766+00	none	\N	\N	\N	\N
58	336	2	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	negative	0.7011371	assigned	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.58779+00	none	\N	\N	\N	\N
59	337	6	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	positive	0.82401377	assigned	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.590262+00	none	\N	\N	\N	\N
60	347	2	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	neutral	0.834002	assigned	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.593315+00	none	\N	\N	\N	\N
61	356	6	The library is quiet, well-lit and the staff are helpful. No complaints there.	\N	positive	0.74629474	assigned	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.596128+00	none	\N	\N	\N	\N
62	363	2	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	neutral	0.88125044	assigned	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.599241+00	none	\N	\N	\N	\N
63	364	4	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	neutral	0.71579623	assigned	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.600632+00	none	\N	\N	\N	\N
64	373	2	The fundamentals (data structures, algorithms, OS) are solid and I'm glad they're mandatory.	\N	positive	0.9450472	assigned	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.603645+00	none	\N	\N	\N	\N
65	381	2	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	negative	0.7487437	assigned	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.606478+00	none	\N	\N	\N	\N
66	382	4	Please add monitors to the common rooms so we can actually pair-program there.	\N	neutral	0.7417012	assigned	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.60777+00	none	\N	\N	\N	\N
67	389	2	More electives around AI, MLOps and data engineering would help a lot — right now there's basically one.	\N	negative	0.7195195	assigned	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.610417+00	none	\N	\N	\N	\N
68	390	6	Study rooms are great but there are never enough of them before exams. The booking system also lets people no-show with no penalty.	\N	negative	0.7480912	assigned	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.611632+00	none	\N	\N	\N	\N
69	397	2	Too much overlap between the data visualization, big data and data mining courses — it's the same content three times.	\N	negative	0.9419376	assigned	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.614614+00	none	\N	\N	\N	\N
70	398	5	WiFi drops constantly in the CB2 classroom during peak hours — SIT-Secure sometimes doesn't even show up in the list.	\N	negative	0.7110059	assigned	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.615993+00	none	\N	\N	\N	\N
71	408	2	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	neutral	0.8413186	assigned	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.619592+00	none	\N	\N	\N	\N
72	409	4	Facilities are okay overall, just wish the gym had longer opening hours on weekends.	\N	neutral	0.8205611	assigned	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.620901+00	none	\N	\N	\N	\N
73	419	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.75406116	assigned	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.623977+00	none	\N	\N	\N	\N
74	429	4	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	negative	0.87395895	assigned	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.626847+00	none	\N	\N	\N	\N
75	439	2	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	negative	0.91187567	assigned	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.629899+00	none	\N	\N	\N	\N
76	440	4	Please add monitors to the common rooms so we can actually pair-program there.	\N	neutral	0.7076133	assigned	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.631235+00	none	\N	\N	\N	\N
77	447	2	Grading feels inconsistent between sections of the same course — two friends handed in similar work and got very different marks.	\N	negative	0.8962144	assigned	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.634431+00	none	\N	\N	\N	\N
78	448	5	Lab computers in the CB building are slow and a few of them won't even run Docker. They badly need an upgrade.	\N	negative	0.8119749	assigned	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.635767+00	none	\N	\N	\N	\N
79	455	2	I like the balance between theory and hands-on labs, but the pace in year 2 is far too fast and a lot of people fall behind.	\N	neutral	0.7948094	assigned	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.638556+00	none	\N	\N	\N	\N
80	456	4	The co-working space needs better air circulation, it gets stuffy by the afternoon.	\N	negative	0.73461705	assigned	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.639872+00	none	\N	\N	\N	\N
81	473	3	Communication from some instructors is only on LINE, which has no searchable history. Assignments should be on Teams or the LMS.	\N	negative	0.7632437	assigned	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.644237+00	none	\N	\N	\N	\N
82	474	4	Old chairs and desks in CB can't hold a laptop and a notebook at the same time.	\N	negative	0.83835703	assigned	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.645578+00	none	\N	\N	\N	\N
83	490	2	Would love more feedback loops during the semester instead of only at the end when it's too late to improve.	\N	neutral	0.8901726	assigned	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.649735+00	none	\N	\N	\N	\N
\.


--
-- Data for Name: submissions; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.submissions (id, form_id, user_id, anonymous_code, respondent_name, submission_status, created_at, updated_at) FROM stdin;
3	2	\N	SES-0001	\N	completed	2026-11-16 19:23:10.592+00	2026-12-18 14:20:52.439201+00
4	2	\N	SES-0002	\N	completed	2026-11-10 18:49:59.756+00	2026-12-18 14:20:52.444502+00
5	2	\N	SES-0003	\N	completed	2026-11-08 16:38:33.33+00	2026-12-18 14:20:52.448007+00
6	2	\N	SES-0004	\N	completed	2026-12-01 20:41:16.515+00	2026-12-18 14:20:52.453018+00
7	2	\N	SES-0005	\N	completed	2026-11-01 19:38:31.653+00	2026-12-18 14:20:52.45612+00
8	2	\N	SES-0006	\N	completed	2026-11-24 14:36:01.368+00	2026-12-18 14:20:52.460771+00
9	2	\N	SES-0007	\N	completed	2026-11-09 06:24:57.27+00	2026-12-18 14:20:52.465475+00
10	2	\N	SES-0008	\N	completed	2026-11-15 16:23:37.099+00	2026-12-18 14:20:52.469064+00
11	2	\N	SES-0009	\N	completed	2026-12-15 09:12:03.687+00	2026-12-18 14:20:52.473511+00
12	2	\N	SES-0010	\N	completed	2026-10-29 11:09:07.915+00	2026-12-18 14:20:52.478282+00
13	2	\N	SES-0011	\N	completed	2026-11-23 17:25:41.55+00	2026-12-18 14:20:52.481193+00
14	2	\N	SES-0012	\N	completed	2026-12-04 07:10:38.122+00	2026-12-18 14:20:52.48642+00
15	2	\N	SES-0013	\N	completed	2026-11-01 10:17:22.457+00	2026-12-18 14:20:52.491061+00
16	2	\N	SES-0014	\N	completed	2026-12-10 03:30:24.029+00	2026-12-18 14:20:52.495449+00
17	2	\N	SES-0015	\N	completed	2026-11-23 15:26:24.037+00	2026-12-18 14:20:52.499597+00
18	2	\N	SES-0016	\N	completed	2026-11-04 09:01:10.884+00	2026-12-18 14:20:52.504381+00
19	2	\N	SES-0017	\N	completed	2026-10-31 02:53:51.187+00	2026-12-18 14:20:52.509114+00
20	2	\N	SES-0018	\N	completed	2026-10-20 21:05:31.228+00	2026-12-18 14:20:52.512011+00
21	2	\N	SES-0019	\N	completed	2026-10-22 21:25:48.286+00	2026-12-18 14:20:52.51614+00
22	2	\N	SES-0020	\N	completed	2026-12-17 20:17:06.264+00	2026-12-18 14:20:52.5206+00
23	2	\N	SES-0021	\N	completed	2026-12-03 15:31:10.45+00	2026-12-18 14:20:52.522744+00
24	2	\N	SES-0022	\N	completed	2026-11-09 13:00:46.957+00	2026-12-18 14:20:52.525482+00
25	2	\N	SES-0023	\N	completed	2026-10-24 13:54:17.442+00	2026-12-18 14:20:52.528497+00
26	2	\N	SES-0024	\N	completed	2026-10-29 09:58:29.998+00	2026-12-18 14:20:52.531511+00
27	2	\N	SES-0025	\N	completed	2026-11-01 14:23:50.809+00	2026-12-18 14:20:52.534503+00
28	2	\N	SES-0026	\N	completed	2026-11-06 20:59:28.048+00	2026-12-18 14:20:52.538966+00
29	2	\N	SES-0027	\N	completed	2026-12-14 21:55:23.129+00	2026-12-18 14:20:52.542953+00
30	2	\N	SES-0028	\N	completed	2026-11-19 12:35:38.912+00	2026-12-18 14:20:52.547273+00
31	2	\N	SES-0029	\N	completed	2026-12-13 18:14:39.312+00	2026-12-18 14:20:52.551798+00
32	2	\N	SES-0030	\N	completed	2026-11-01 10:53:47.963+00	2026-12-18 14:20:52.55467+00
33	2	\N	SES-0031	\N	completed	2026-11-15 04:49:54.594+00	2026-12-18 14:20:52.559221+00
34	2	\N	SES-0032	\N	completed	2026-11-02 20:17:18.585+00	2026-12-18 14:20:52.5622+00
35	2	\N	SES-0033	\N	completed	2026-12-07 07:22:16.523+00	2026-12-18 14:20:52.566349+00
36	2	\N	SES-0034	\N	completed	2026-10-20 19:07:21.08+00	2026-12-18 14:20:52.570627+00
37	2	\N	SES-0035	\N	completed	2026-11-27 06:17:02.287+00	2026-12-18 14:20:52.575682+00
38	2	\N	SES-0036	\N	completed	2026-11-08 09:54:50.241+00	2026-12-18 14:20:52.580493+00
39	2	\N	SES-0037	\N	completed	2026-12-15 10:11:47.419+00	2026-12-18 14:20:52.584443+00
40	2	\N	SES-0038	\N	completed	2026-11-07 00:19:32.119+00	2026-12-18 14:20:52.585794+00
41	2	\N	SES-0039	\N	completed	2026-10-21 04:56:20.567+00	2026-12-18 14:20:52.590911+00
42	2	\N	SES-0040	\N	completed	2026-12-06 08:25:43.332+00	2026-12-18 14:20:52.593919+00
43	2	\N	SES-0041	\N	completed	2026-10-31 14:52:36.371+00	2026-12-18 14:20:52.5968+00
44	2	\N	SES-0042	\N	completed	2026-11-17 09:57:40.945+00	2026-12-18 14:20:52.601324+00
45	2	\N	SES-0043	\N	completed	2026-11-30 00:37:45.377+00	2026-12-18 14:20:52.60431+00
46	2	\N	SES-0044	\N	completed	2026-10-24 01:34:42.804+00	2026-12-18 14:20:52.60843+00
47	2	\N	SES-0045	\N	completed	2026-11-13 06:04:37.142+00	2026-12-18 14:20:52.612225+00
48	2	\N	SES-0046	\N	completed	2026-11-01 11:42:19.08+00	2026-12-18 14:20:52.616784+00
49	2	\N	SES-0047	\N	completed	2026-10-30 03:08:14.419+00	2026-12-18 14:20:52.621588+00
50	2	\N	SES-0048	\N	completed	2026-10-25 02:04:14.57+00	2026-12-18 14:20:52.624619+00
51	2	\N	SES-0049	\N	completed	2026-12-02 18:55:13.063+00	2026-12-18 14:20:52.627518+00
52	2	\N	SES-0050	\N	completed	2026-12-06 08:14:33.498+00	2026-12-18 14:20:52.63187+00
53	2	\N	SES-0051	\N	completed	2026-12-09 07:05:40.949+00	2026-12-18 14:20:52.636451+00
54	2	\N	SES-0052	\N	completed	2026-10-24 20:19:51.562+00	2026-12-18 14:20:52.640514+00
55	2	\N	SES-0053	\N	completed	2026-11-10 22:05:03.853+00	2026-12-18 14:20:52.641922+00
56	2	\N	SES-0054	\N	completed	2026-12-04 11:07:04.343+00	2026-12-18 14:20:52.646187+00
57	2	\N	SES-0055	\N	completed	2026-11-15 14:45:38.475+00	2026-12-18 14:20:52.647567+00
58	3	\N	\N	Pim K.	completed	2026-09-01 15:51:00+00	2026-09-01 15:51:00+00
59	3	\N	\N	Anan P.	completed	2026-09-01 16:44:00+00	2026-09-01 16:44:00+00
60	3	\N	\N	Malee J.	completed	2026-09-01 17:37:00+00	2026-09-01 17:37:00+00
61	3	\N	\N	Somchai H.	completed	2026-09-01 18:30:00+00	2026-09-01 18:30:00+00
62	3	\N	\N	Ying M.	completed	2026-09-02 09:23:00+00	2026-09-02 09:23:00+00
63	3	\N	\N	Chai D.	completed	2026-09-02 10:16:00+00	2026-09-02 10:16:00+00
64	3	\N	\N	Dao L.	completed	2026-09-02 11:09:00+00	2026-09-02 11:09:00+00
65	3	\N	\N	Niran B.	completed	2026-09-02 12:02:00+00	2026-09-02 12:02:00+00
66	3	\N	\N	Kanya N.	completed	2026-09-03 13:55:00+00	2026-09-03 13:55:00+00
67	3	\N	\N	Tawan C.	completed	2026-09-03 14:48:00+00	2026-09-03 14:48:00+00
68	3	\N	\N	Fah R.	completed	2026-09-03 15:41:00+00	2026-09-03 15:41:00+00
69	3	\N	\N	Arthit W.	completed	2026-09-03 16:34:00+00	2026-09-03 16:34:00+00
70	3	\N	\N	Krit K.	completed	2026-09-04 09:13:00+00	2026-09-04 09:13:00+00
71	3	\N	\N	Pim P.	completed	2026-09-04 10:06:00+00	2026-09-04 10:06:00+00
72	3	\N	\N	Ploy T.	completed	2026-09-04 17:27:00+00	2026-09-04 17:27:00+00
73	3	\N	\N	Nok S.	completed	2026-09-04 18:20:00+00	2026-09-04 18:20:00+00
74	3	\N	\N	Anan J.	completed	2026-09-05 11:59:00+00	2026-09-05 11:59:00+00
75	3	\N	\N	Malee H.	completed	2026-09-05 12:52:00+00	2026-09-05 12:52:00+00
76	3	\N	\N	Somchai V.	completed	2026-09-05 13:45:00+00	2026-09-05 13:45:00+00
77	3	\N	\N	Ying D.	completed	2026-09-05 14:38:00+00	2026-09-05 14:38:00+00
78	3	\N	\N	Chai L.	completed	2026-09-06 15:31:00+00	2026-09-06 15:31:00+00
79	3	\N	\N	Dao B.	completed	2026-09-06 16:24:00+00	2026-09-06 16:24:00+00
80	3	\N	\N	Niran N.	completed	2026-09-06 17:17:00+00	2026-09-06 17:17:00+00
81	3	\N	\N	Kanya C.	completed	2026-09-06 18:10:00+00	2026-09-06 18:10:00+00
82	3	\N	\N	Tawan R.	completed	2026-09-07 09:03:00+00	2026-09-07 09:03:00+00
83	3	\N	\N	Fah W.	completed	2026-09-07 10:56:00+00	2026-09-07 10:56:00+00
84	3	\N	\N	Arthit T.	completed	2026-09-07 11:49:00+00	2026-09-07 11:49:00+00
85	3	\N	\N	Ploy S.	completed	2026-09-08 12:42:00+00	2026-09-08 12:42:00+00
86	3	\N	\N	Nok K.	completed	2026-09-08 13:35:00+00	2026-09-08 13:35:00+00
87	3	\N	\N	Krit P.	completed	2026-09-08 14:28:00+00	2026-09-08 14:28:00+00
88	3	\N	\N	Pim J.	completed	2026-09-08 15:21:00+00	2026-09-08 15:21:00+00
89	3	\N	\N	Ying L.	completed	2026-09-09 09:53:00+00	2026-09-09 09:53:00+00
90	3	\N	\N	Anan H.	completed	2026-09-09 16:14:00+00	2026-09-09 16:14:00+00
91	3	\N	\N	Malee V.	completed	2026-09-09 17:07:00+00	2026-09-09 17:07:00+00
92	3	\N	\N	Somchai M.	completed	2026-09-09 18:00:00+00	2026-09-09 18:00:00+00
93	3	\N	\N	Chai B.	completed	2026-09-10 10:46:00+00	2026-09-10 10:46:00+00
94	3	\N	\N	Dao N.	completed	2026-09-10 11:39:00+00	2026-09-10 11:39:00+00
95	3	\N	\N	Niran C.	completed	2026-09-10 12:32:00+00	2026-09-10 12:32:00+00
96	3	\N	\N	Kanya R.	completed	2026-09-10 13:25:00+00	2026-09-10 13:25:00+00
97	3	\N	\N	Tawan W.	completed	2026-09-11 14:18:00+00	2026-09-11 14:18:00+00
98	3	\N	\N	Fah T.	completed	2026-09-11 15:11:00+00	2026-09-11 15:11:00+00
99	3	\N	\N	Arthit S.	completed	2026-09-11 16:04:00+00	2026-09-11 16:04:00+00
100	3	\N	\N	Ploy K.	completed	2026-09-11 17:57:00+00	2026-09-11 17:57:00+00
101	3	\N	\N	Krit J.	completed	2026-09-12 09:43:00+00	2026-09-12 09:43:00+00
102	3	\N	\N	Pim H.	completed	2026-09-12 10:36:00+00	2026-09-12 10:36:00+00
103	3	\N	\N	Anan V.	completed	2026-09-12 11:29:00+00	2026-09-12 11:29:00+00
104	3	\N	\N	Nok P.	completed	2026-09-12 18:50:00+00	2026-09-12 18:50:00+00
105	3	\N	\N	Malee M.	completed	2026-09-13 12:22:00+00	2026-09-13 12:22:00+00
106	3	\N	\N	Somchai D.	completed	2026-09-13 13:15:00+00	2026-09-13 13:15:00+00
107	3	\N	\N	Ying B.	completed	2026-09-13 14:08:00+00	2026-09-13 14:08:00+00
108	3	\N	\N	Chai N.	completed	2026-09-14 15:01:00+00	2026-09-14 15:01:00+00
109	3	\N	\N	Dao C.	completed	2026-09-14 16:54:00+00	2026-09-14 16:54:00+00
110	3	\N	\N	Niran R.	completed	2026-09-14 17:47:00+00	2026-09-14 17:47:00+00
111	3	\N	\N	Tawan T.	completed	2026-09-15 09:33:00+00	2026-09-15 09:33:00+00
112	3	\N	\N	Fah S.	completed	2026-09-15 10:26:00+00	2026-09-15 10:26:00+00
113	3	\N	\N	Arthit K.	completed	2026-09-15 11:19:00+00	2026-09-15 11:19:00+00
114	3	\N	\N	Kanya W.	completed	2026-09-15 18:40:00+00	2026-09-15 18:40:00+00
115	3	\N	\N	Ploy P.	completed	2026-09-16 12:12:00+00	2026-09-16 12:12:00+00
116	3	\N	\N	Nok J.	completed	2026-09-16 13:05:00+00	2026-09-16 13:05:00+00
117	3	\N	\N	Krit H.	completed	2026-09-16 14:58:00+00	2026-09-16 14:58:00+00
118	3	\N	\N	Pim V.	completed	2026-09-16 15:51:00+00	2026-09-16 15:51:00+00
119	3	\N	\N	Ying N.	completed	2026-09-17 09:23:00+00	2026-09-17 09:23:00+00
120	3	\N	\N	Anan M.	completed	2026-09-17 16:44:00+00	2026-09-17 16:44:00+00
121	3	\N	\N	Malee D.	completed	2026-09-17 17:37:00+00	2026-09-17 17:37:00+00
122	3	\N	\N	Somchai L.	completed	2026-09-17 18:30:00+00	2026-09-17 18:30:00+00
123	3	\N	\N	Chai C.	completed	2026-09-18 10:16:00+00	2026-09-18 10:16:00+00
124	3	\N	\N	Dao R.	completed	2026-09-18 11:09:00+00	2026-09-18 11:09:00+00
125	3	\N	\N	Niran W.	completed	2026-09-18 12:02:00+00	2026-09-18 12:02:00+00
126	3	\N	\N	Kanya T.	completed	2026-09-18 13:55:00+00	2026-09-18 13:55:00+00
127	3	\N	\N	Tawan S.	completed	2026-09-19 14:48:00+00	2026-09-19 14:48:00+00
128	3	\N	\N	Fah K.	completed	2026-09-19 15:41:00+00	2026-09-19 15:41:00+00
129	3	\N	\N	Arthit P.	completed	2026-09-19 16:34:00+00	2026-09-19 16:34:00+00
130	3	\N	\N	Ploy J.	completed	2026-09-19 17:27:00+00	2026-09-19 17:27:00+00
131	3	\N	\N	Krit V.	completed	2026-09-20 09:13:00+00	2026-09-20 09:13:00+00
132	3	\N	\N	Pim M.	completed	2026-09-20 10:06:00+00	2026-09-20 10:06:00+00
133	3	\N	\N	Anan D.	completed	2026-09-20 11:59:00+00	2026-09-20 11:59:00+00
134	3	\N	\N	Nok H.	completed	2026-09-20 18:20:00+00	2026-09-20 18:20:00+00
135	3	\N	\N	Malee L.	completed	2026-09-21 12:52:00+00	2026-09-21 12:52:00+00
136	3	\N	\N	Somchai B.	completed	2026-09-21 13:45:00+00	2026-09-21 13:45:00+00
137	3	\N	\N	Ying C.	completed	2026-09-21 14:38:00+00	2026-09-21 14:38:00+00
138	3	\N	\N	Chai R.	completed	2026-09-21 15:31:00+00	2026-09-21 15:31:00+00
139	3	\N	\N	Tawan K.	completed	2026-09-22 09:03:00+00	2026-09-22 09:03:00+00
140	3	\N	\N	Dao W.	completed	2026-09-22 16:24:00+00	2026-09-22 16:24:00+00
141	3	\N	\N	Niran T.	completed	2026-09-22 17:17:00+00	2026-09-22 17:17:00+00
142	3	\N	\N	Kanya S.	completed	2026-09-22 18:10:00+00	2026-09-22 18:10:00+00
143	3	\N	\N	Fah P.	completed	2026-09-23 10:56:00+00	2026-09-23 10:56:00+00
144	3	\N	\N	Arthit J.	completed	2026-09-23 11:49:00+00	2026-09-23 11:49:00+00
145	3	\N	\N	Ploy H.	completed	2026-09-23 12:42:00+00	2026-09-23 12:42:00+00
146	3	\N	\N	Nok V.	completed	2026-09-23 13:35:00+00	2026-09-23 13:35:00+00
147	3	\N	\N	Krit M.	completed	2026-09-24 14:28:00+00	2026-09-24 14:28:00+00
148	3	\N	\N	Pim D.	completed	2026-09-24 15:21:00+00	2026-09-24 15:21:00+00
149	3	\N	\N	Anan L.	completed	2026-09-24 16:14:00+00	2026-09-24 16:14:00+00
150	3	\N	\N	Malee B.	completed	2026-09-24 17:07:00+00	2026-09-24 17:07:00+00
151	3	\N	\N	Ying R.	completed	2026-09-25 09:53:00+00	2026-09-25 09:53:00+00
152	3	\N	\N	Chai W.	completed	2026-09-25 10:46:00+00	2026-09-25 10:46:00+00
153	3	\N	\N	Dao T.	completed	2026-09-25 11:39:00+00	2026-09-25 11:39:00+00
154	3	\N	\N	Somchai N.	completed	2026-09-25 18:00:00+00	2026-09-25 18:00:00+00
155	3	\N	\N	Niran S.	completed	2026-09-26 12:32:00+00	2026-09-26 12:32:00+00
156	3	\N	\N	Kanya K.	completed	2026-09-26 13:25:00+00	2026-09-26 13:25:00+00
157	3	\N	\N	Tawan P.	completed	2026-09-26 14:18:00+00	2026-09-26 14:18:00+00
158	3	\N	\N	Fah J.	completed	2026-09-26 15:11:00+00	2026-09-26 15:11:00+00
159	3	\N	\N	Arthit H.	completed	2026-09-27 16:04:00+00	2026-09-27 16:04:00+00
160	3	\N	\N	Ploy V.	completed	2026-09-27 17:57:00+00	2026-09-27 17:57:00+00
161	3	\N	\N	Nok M.	completed	2026-09-27 18:50:00+00	2026-09-27 18:50:00+00
162	3	\N	\N	Krit D.	completed	2026-09-28 09:43:00+00	2026-09-28 09:43:00+00
163	3	\N	\N	Pim L.	completed	2026-09-28 10:36:00+00	2026-09-28 10:36:00+00
164	3	\N	\N	Anan B.	completed	2026-09-28 11:29:00+00	2026-09-28 11:29:00+00
165	3	\N	\N	Malee N.	completed	2026-09-29 12:22:00+00	2026-09-29 12:22:00+00
166	3	\N	\N	Somchai C.	completed	2026-09-29 13:15:00+00	2026-09-29 13:15:00+00
167	3	\N	\N	Ying W.	completed	2026-09-29 14:08:00+00	2026-09-29 14:08:00+00
168	3	\N	\N	Chai T.	completed	2026-09-29 15:01:00+00	2026-09-29 15:01:00+00
169	3	\N	\N	Tawan J.	completed	2026-09-30 09:33:00+00	2026-09-30 09:33:00+00
170	3	\N	\N	Dao S.	completed	2026-09-30 16:54:00+00	2026-09-30 16:54:00+00
171	3	\N	\N	Niran K.	completed	2026-09-30 17:47:00+00	2026-09-30 17:47:00+00
172	3	\N	\N	Kanya P.	completed	2026-09-30 18:40:00+00	2026-09-30 18:40:00+00
173	3	\N	\N	Fah H.	completed	2026-10-01 10:26:00+00	2026-10-01 10:26:00+00
174	3	\N	\N	Arthit V.	completed	2026-10-01 11:19:00+00	2026-10-01 11:19:00+00
175	3	\N	\N	Ploy M.	completed	2026-10-01 12:12:00+00	2026-10-01 12:12:00+00
176	3	\N	\N	Nok D.	completed	2026-10-01 13:05:00+00	2026-10-01 13:05:00+00
177	3	\N	\N	Krit L.	completed	2026-10-02 14:58:00+00	2026-10-02 14:58:00+00
178	3	\N	\N	Pim B.	completed	2026-10-02 15:51:00+00	2026-10-02 15:51:00+00
179	3	\N	\N	Anan N.	completed	2026-10-02 16:44:00+00	2026-10-02 16:44:00+00
180	3	\N	\N	Malee C.	completed	2026-10-02 17:37:00+00	2026-10-02 17:37:00+00
181	3	\N	\N	Ying T.	completed	2026-10-03 09:23:00+00	2026-10-03 09:23:00+00
182	3	\N	\N	Chai S.	completed	2026-10-03 10:16:00+00	2026-10-03 10:16:00+00
183	3	\N	\N	Dao K.	completed	2026-10-03 11:09:00+00	2026-10-03 11:09:00+00
184	3	\N	\N	Somchai R.	completed	2026-10-03 18:30:00+00	2026-10-03 18:30:00+00
185	3	\N	\N	Niran P.	completed	2026-10-04 12:02:00+00	2026-10-04 12:02:00+00
186	3	\N	\N	Kanya J.	completed	2026-10-04 13:55:00+00	2026-10-04 13:55:00+00
187	3	\N	\N	Tawan H.	completed	2026-10-04 14:48:00+00	2026-10-04 14:48:00+00
188	3	\N	\N	Fah V.	completed	2026-10-04 15:41:00+00	2026-10-04 15:41:00+00
189	3	\N	\N	Arthit M.	completed	2026-10-05 16:34:00+00	2026-10-05 16:34:00+00
190	3	\N	\N	Ploy D.	completed	2026-10-05 17:27:00+00	2026-10-05 17:27:00+00
191	3	\N	\N	Nok L.	completed	2026-10-05 18:20:00+00	2026-10-05 18:20:00+00
192	3	\N	\N	Krit B.	completed	2026-10-06 09:13:00+00	2026-10-06 09:13:00+00
193	3	\N	\N	Pim N.	completed	2026-10-06 10:06:00+00	2026-10-06 10:06:00+00
194	3	\N	\N	Anan C.	completed	2026-10-06 11:59:00+00	2026-10-06 11:59:00+00
195	3	\N	\N	Malee R.	completed	2026-10-06 12:52:00+00	2026-10-06 12:52:00+00
196	3	\N	\N	Somchai W.	completed	2026-10-07 13:45:00+00	2026-10-07 13:45:00+00
197	3	\N	\N	Ying S.	completed	2026-10-07 14:38:00+00	2026-10-07 14:38:00+00
198	3	\N	\N	Chai K.	completed	2026-10-07 15:31:00+00	2026-10-07 15:31:00+00
199	3	\N	\N	Dao P.	completed	2026-10-07 16:24:00+00	2026-10-07 16:24:00+00
200	3	\N	\N	Tawan V.	completed	2026-10-08 09:03:00+00	2026-10-08 09:03:00+00
201	3	\N	\N	Fah M.	completed	2026-10-08 10:56:00+00	2026-10-08 10:56:00+00
202	3	\N	\N	Niran J.	completed	2026-10-08 17:17:00+00	2026-10-08 17:17:00+00
203	3	\N	\N	Kanya H.	completed	2026-10-08 18:10:00+00	2026-10-08 18:10:00+00
204	3	\N	\N	Arthit D.	completed	2026-10-09 11:49:00+00	2026-10-09 11:49:00+00
205	3	\N	\N	Ploy L.	completed	2026-10-09 12:42:00+00	2026-10-09 12:42:00+00
206	3	\N	\N	Nok B.	completed	2026-10-09 13:35:00+00	2026-10-09 13:35:00+00
207	3	\N	\N	Krit N.	completed	2026-10-09 14:28:00+00	2026-10-09 14:28:00+00
208	3	\N	\N	Pim C.	completed	2026-10-10 15:21:00+00	2026-10-10 15:21:00+00
209	3	\N	\N	Anan R.	completed	2026-10-10 16:14:00+00	2026-10-10 16:14:00+00
210	3	\N	\N	Malee W.	completed	2026-10-10 17:07:00+00	2026-10-10 17:07:00+00
211	3	\N	\N	Somchai T.	completed	2026-10-10 18:00:00+00	2026-10-10 18:00:00+00
212	3	\N	\N	Ying K.	completed	2026-10-11 09:53:00+00	2026-10-11 09:53:00+00
213	3	\N	\N	Chai P.	completed	2026-10-11 10:46:00+00	2026-10-11 10:46:00+00
214	3	\N	\N	Dao J.	completed	2026-10-11 11:39:00+00	2026-10-11 11:39:00+00
215	3	\N	\N	Niran H.	completed	2026-10-11 12:32:00+00	2026-10-11 12:32:00+00
216	3	\N	\N	Kanya V.	completed	2026-10-12 13:25:00+00	2026-10-12 13:25:00+00
217	3	\N	\N	Tawan M.	completed	2026-10-12 14:18:00+00	2026-10-12 14:18:00+00
218	3	\N	\N	Fah D.	completed	2026-10-12 15:11:00+00	2026-10-12 15:11:00+00
219	3	\N	\N	Krit C.	completed	2026-10-13 09:43:00+00	2026-10-13 09:43:00+00
220	3	\N	\N	Arthit L.	completed	2026-10-13 16:04:00+00	2026-10-13 16:04:00+00
221	3	\N	\N	Ploy B.	completed	2026-10-13 17:57:00+00	2026-10-13 17:57:00+00
222	3	\N	\N	Nok N.	completed	2026-10-13 18:50:00+00	2026-10-13 18:50:00+00
223	3	\N	\N	Pim R.	completed	2026-10-14 10:36:00+00	2026-10-14 10:36:00+00
224	3	\N	\N	Anan W.	completed	2026-10-14 11:29:00+00	2026-10-14 11:29:00+00
225	3	\N	\N	Malee T.	completed	2026-10-14 12:22:00+00	2026-10-14 12:22:00+00
226	3	\N	\N	Somchai S.	completed	2026-10-14 13:15:00+00	2026-10-14 13:15:00+00
227	3	\N	\N	Ying P.	completed	2026-10-15 14:08:00+00	2026-10-15 14:08:00+00
228	3	\N	\N	Chai J.	completed	2026-10-15 15:01:00+00	2026-10-15 15:01:00+00
229	3	\N	\N	Dao H.	completed	2026-10-15 16:54:00+00	2026-10-15 16:54:00+00
230	3	\N	\N	Niran V.	completed	2026-10-15 17:47:00+00	2026-10-15 17:47:00+00
231	3	\N	\N	Tawan D.	completed	2026-10-16 09:33:00+00	2026-10-16 09:33:00+00
232	3	\N	\N	Fah L.	completed	2026-10-16 10:26:00+00	2026-10-16 10:26:00+00
233	3	\N	\N	Arthit B.	completed	2026-10-16 11:19:00+00	2026-10-16 11:19:00+00
234	3	\N	\N	Kanya M.	completed	2026-10-16 18:40:00+00	2026-10-16 18:40:00+00
235	3	\N	\N	Ploy N.	completed	2026-10-17 12:12:00+00	2026-10-17 12:12:00+00
236	3	\N	\N	Nok C.	completed	2026-10-17 13:05:00+00	2026-10-17 13:05:00+00
237	3	\N	\N	Krit R.	completed	2026-10-17 14:58:00+00	2026-10-17 14:58:00+00
238	3	\N	\N	Pim W.	completed	2026-10-17 15:51:00+00	2026-10-17 15:51:00+00
239	3	\N	\N	Anan T.	completed	2026-10-18 16:44:00+00	2026-10-18 16:44:00+00
240	3	\N	\N	Malee S.	completed	2026-10-18 17:37:00+00	2026-10-18 17:37:00+00
241	3	\N	\N	Somchai K.	completed	2026-10-18 18:30:00+00	2026-10-18 18:30:00+00
242	3	\N	\N	Ying J.	completed	2026-10-19 09:23:00+00	2026-10-19 09:23:00+00
243	3	\N	\N	Chai H.	completed	2026-10-19 10:16:00+00	2026-10-19 10:16:00+00
244	3	\N	\N	Dao V.	completed	2026-10-19 11:09:00+00	2026-10-19 11:09:00+00
245	3	\N	\N	Niran M.	completed	2026-10-20 12:02:00+00	2026-10-20 12:02:00+00
246	3	\N	\N	Kanya D.	completed	2026-10-20 13:55:00+00	2026-10-20 13:55:00+00
247	3	\N	\N	Tawan L.	completed	2026-10-20 14:48:00+00	2026-10-20 14:48:00+00
248	3	\N	\N	Fah B.	completed	2026-10-20 15:41:00+00	2026-10-20 15:41:00+00
249	3	\N	\N	Krit W.	completed	2026-10-21 09:13:00+00	2026-10-21 09:13:00+00
250	3	\N	\N	Arthit N.	completed	2026-10-21 16:34:00+00	2026-10-21 16:34:00+00
251	3	\N	\N	Ploy C.	completed	2026-10-21 17:27:00+00	2026-10-21 17:27:00+00
252	3	\N	\N	Nok R.	completed	2026-10-21 18:20:00+00	2026-10-21 18:20:00+00
253	3	\N	\N	Pim T.	completed	2026-10-22 10:06:00+00	2026-10-22 10:06:00+00
254	3	\N	\N	Anan S.	completed	2026-10-22 11:59:00+00	2026-10-22 11:59:00+00
255	3	\N	\N	Malee K.	completed	2026-10-22 12:52:00+00	2026-10-22 12:52:00+00
256	3	\N	\N	Somchai P.	completed	2026-10-22 13:45:00+00	2026-10-22 13:45:00+00
257	3	\N	\N	Ying H.	completed	2026-10-23 14:38:00+00	2026-10-23 14:38:00+00
258	3	\N	\N	Chai V.	completed	2026-10-23 15:31:00+00	2026-10-23 15:31:00+00
259	3	\N	\N	Dao M.	completed	2026-10-23 16:24:00+00	2026-10-23 16:24:00+00
260	3	\N	\N	Niran D.	completed	2026-10-23 17:17:00+00	2026-10-23 17:17:00+00
261	3	\N	\N	Tawan B.	completed	2026-10-24 09:03:00+00	2026-10-24 09:03:00+00
262	3	\N	\N	Fah N.	completed	2026-10-24 10:56:00+00	2026-10-24 10:56:00+00
263	3	\N	\N	Arthit C.	completed	2026-10-24 11:49:00+00	2026-10-24 11:49:00+00
264	3	\N	\N	Kanya L.	completed	2026-10-24 18:10:00+00	2026-10-24 18:10:00+00
265	3	\N	\N	Ploy R.	completed	2026-10-25 12:42:00+00	2026-10-25 12:42:00+00
266	3	\N	\N	Nok W.	completed	2026-10-25 13:35:00+00	2026-10-25 13:35:00+00
267	3	\N	\N	Krit T.	completed	2026-10-25 14:28:00+00	2026-10-25 14:28:00+00
268	3	\N	\N	Pim S.	completed	2026-10-25 15:21:00+00	2026-10-25 15:21:00+00
269	3	\N	\N	Anan K.	completed	2026-10-25 19:15:00+00	2026-10-25 19:15:00+00
270	3	\N	\N	Malee P.	completed	2026-10-25 20:15:00+00	2026-10-25 20:15:00+00
271	3	\N	\N	Somchai J.	completed	2026-10-25 21:15:00+00	2026-10-25 21:15:00+00
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: gnp
--

COPY public.users (id, full_name, email, password, role, organization_id, created_at, updated_at, avatar_key) FROM stdin;
2	Admin User	admin@sit.kmutt.ac.th	$2b$10$99K2XQAeewm/AECDdXJPmOGr4OaF3FtIfOdyrA1quugjnaJMxio4m	admin	1	2026-06-01 14:20:52.375+00	2026-12-18 14:20:52.376595+00	\N
3	OpenGNP demo	demo@opengnp.invalid	\N	user	\N	2026-12-18 14:20:52.718851+00	2026-12-18 14:20:52.718851+00	\N
\.


--
-- Name: ai_model_runs_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.ai_model_runs_id_seq', 1, true);


--
-- Name: answers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.answers_id_seq', 1372, true);


--
-- Name: canonical_topics_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.canonical_topics_id_seq', 7, true);


--
-- Name: field_options_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.field_options_id_seq', 36, true);


--
-- Name: folders_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.folders_id_seq', 1, true);


--
-- Name: form_allowed_users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.form_allowed_users_id_seq', 1, false);


--
-- Name: form_collaborators_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.form_collaborators_id_seq', 1, false);


--
-- Name: form_fields_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.form_fields_id_seq', 13, true);


--
-- Name: forms_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.forms_id_seq', 3, true);


--
-- Name: organizations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.organizations_id_seq', 1, true);


--
-- Name: points_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.points_id_seq', 83, true);


--
-- Name: submissions_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.submissions_id_seq', 271, true);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: gnp
--

SELECT pg_catalog.setval('public.users_id_seq', 3, true);


--
-- Name: ai_model_runs ai_model_runs_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.ai_model_runs
    ADD CONSTRAINT ai_model_runs_pkey PRIMARY KEY (id);


--
-- Name: answers answers_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.answers
    ADD CONSTRAINT answers_pkey PRIMARY KEY (id);


--
-- Name: canonical_topics canonical_topics_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.canonical_topics
    ADD CONSTRAINT canonical_topics_pkey PRIMARY KEY (id);


--
-- Name: field_options field_options_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.field_options
    ADD CONSTRAINT field_options_pkey PRIMARY KEY (id);


--
-- Name: folders folders_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.folders
    ADD CONSTRAINT folders_pkey PRIMARY KEY (id);


--
-- Name: form_allowed_users form_allowed_users_form_id_email_key; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_allowed_users
    ADD CONSTRAINT form_allowed_users_form_id_email_key UNIQUE (email, form_id);


--
-- Name: form_allowed_users form_allowed_users_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_allowed_users
    ADD CONSTRAINT form_allowed_users_pkey PRIMARY KEY (id);


--
-- Name: form_collaborators form_collaborators_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_collaborators
    ADD CONSTRAINT form_collaborators_pkey PRIMARY KEY (id);


--
-- Name: form_fields form_fields_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_fields
    ADD CONSTRAINT form_fields_pkey PRIMARY KEY (id);


--
-- Name: form_opens form_opens_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_opens
    ADD CONSTRAINT form_opens_pkey PRIMARY KEY (form_id, user_id);


--
-- Name: forms forms_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms
    ADD CONSTRAINT forms_pkey PRIMARY KEY (id);


--
-- Name: organizations organizations_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.organizations
    ADD CONSTRAINT organizations_pkey PRIMARY KEY (id);


--
-- Name: points points_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.points
    ADD CONSTRAINT points_pkey PRIMARY KEY (id);


--
-- Name: submissions submissions_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.submissions
    ADD CONSTRAINT submissions_pkey PRIMARY KEY (id);


--
-- Name: forms uq_form_public_token; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms
    ADD CONSTRAINT uq_form_public_token UNIQUE (public_token);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: idx_ai_model_runs_form; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_ai_model_runs_form ON public.ai_model_runs USING btree (form_id, started_at);


--
-- Name: idx_answers_answer_option_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_answers_answer_option_id ON public.answers USING btree (answer_option_id);


--
-- Name: idx_answers_field_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_answers_field_id ON public.answers USING btree (field_id);


--
-- Name: idx_answers_submission_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_answers_submission_id ON public.answers USING btree (submission_id);


--
-- Name: idx_answers_to_decompose; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_answers_to_decompose ON public.answers USING btree (id) WHERE ((decomposed_at IS NULL) AND (answer_text IS NOT NULL));


--
-- Name: idx_canonical_topics_form_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_canonical_topics_form_id ON public.canonical_topics USING btree (form_id);


--
-- Name: idx_field_options_field_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_field_options_field_id ON public.field_options USING btree (field_id);


--
-- Name: idx_folders_parent_folder_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_folders_parent_folder_id ON public.folders USING btree (parent_folder_id);


--
-- Name: idx_form_collaborators_email; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_form_collaborators_email ON public.form_collaborators USING btree (lower((email)::text));


--
-- Name: idx_form_collaborators_user_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_form_collaborators_user_id ON public.form_collaborators USING btree (user_id);


--
-- Name: idx_form_fields_form_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_form_fields_form_id ON public.form_fields USING btree (form_id);


--
-- Name: idx_form_opens_user_recent; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_form_opens_user_recent ON public.form_opens USING btree (user_id, opened_at);


--
-- Name: idx_forms_admin_status; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_forms_admin_status ON public.forms USING btree (admin_id, status);


--
-- Name: idx_forms_folder_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_forms_folder_id ON public.forms USING btree (folder_id);


--
-- Name: idx_forms_organization_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_forms_organization_id ON public.forms USING btree (organization_id);


--
-- Name: idx_points_answer_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_points_answer_id ON public.points USING btree (answer_id);


--
-- Name: idx_points_pending; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_points_pending ON public.points USING btree (id) WHERE ((processing_status)::text = 'pending'::text);


--
-- Name: idx_points_topic; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_points_topic ON public.points USING btree (canonical_topic_id) WHERE (canonical_topic_id IS NOT NULL);


--
-- Name: idx_submissions_form_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_submissions_form_id ON public.submissions USING btree (form_id);


--
-- Name: idx_submissions_user_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_submissions_user_id ON public.submissions USING btree (user_id);


--
-- Name: idx_users_organization_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE INDEX idx_users_organization_id ON public.users USING btree (organization_id);


--
-- Name: uq_folder_sibling_name; Type: INDEX; Schema: public; Owner: gnp
--

CREATE UNIQUE INDEX uq_folder_sibling_name ON public.folders USING btree (admin_id, COALESCE(parent_folder_id, 0), lower((folder_name)::text));


--
-- Name: uq_form_collaborator_email; Type: INDEX; Schema: public; Owner: gnp
--

CREATE UNIQUE INDEX uq_form_collaborator_email ON public.form_collaborators USING btree (form_id, lower((email)::text));


--
-- Name: uq_forms_url_id; Type: INDEX; Schema: public; Owner: gnp
--

CREATE UNIQUE INDEX uq_forms_url_id ON public.forms USING btree (url_id);


--
-- Name: ai_model_runs trg_ai_model_runs_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_ai_model_runs_updated_at BEFORE UPDATE ON public.ai_model_runs FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: ai_model_runs trg_ai_runs_notify; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_ai_runs_notify AFTER INSERT ON public.ai_model_runs FOR EACH ROW EXECUTE FUNCTION public.notify_form_event();


--
-- Name: answers trg_answers_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_answers_updated_at BEFORE UPDATE ON public.answers FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: canonical_topics trg_canonical_topics_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_canonical_topics_updated_at BEFORE UPDATE ON public.canonical_topics FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: field_options trg_field_options_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_field_options_updated_at BEFORE UPDATE ON public.field_options FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: folders trg_folders_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_folders_updated_at BEFORE UPDATE ON public.folders FOR EACH ROW EXECUTE FUNCTION public.set_updated_at_unless_placement();


--
-- Name: form_allowed_users trg_form_allowed_users_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_form_allowed_users_updated_at BEFORE UPDATE ON public.form_allowed_users FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: form_collaborators trg_form_collaborators_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_form_collaborators_updated_at BEFORE UPDATE ON public.form_collaborators FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: form_fields trg_form_fields_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_form_fields_updated_at BEFORE UPDATE ON public.form_fields FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: forms trg_forms_notify; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_forms_notify AFTER UPDATE ON public.forms FOR EACH ROW EXECUTE FUNCTION public.notify_form_event();


--
-- Name: forms trg_forms_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_forms_updated_at BEFORE UPDATE ON public.forms FOR EACH ROW EXECUTE FUNCTION public.set_updated_at_unless_placement();


--
-- Name: organizations trg_organizations_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_organizations_updated_at BEFORE UPDATE ON public.organizations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: points trg_points_unassign_on_topic_removed; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_points_unassign_on_topic_removed BEFORE UPDATE OF canonical_topic_id ON public.points FOR EACH ROW EXECUTE FUNCTION public.points_unassign_on_topic_removed();


--
-- Name: points trg_points_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_points_updated_at BEFORE UPDATE ON public.points FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: submissions trg_submissions_notify; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_submissions_notify AFTER INSERT ON public.submissions FOR EACH ROW EXECUTE FUNCTION public.notify_form_event();


--
-- Name: submissions trg_submissions_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_submissions_updated_at BEFORE UPDATE ON public.submissions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: users trg_users_updated_at; Type: TRIGGER; Schema: public; Owner: gnp
--

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON public.users FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: form_allowed_users fk_allowed_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_allowed_users
    ADD CONSTRAINT fk_allowed_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: form_allowed_users fk_allowed_user; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_allowed_users
    ADD CONSTRAINT fk_allowed_user FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: answers fk_answer_field; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.answers
    ADD CONSTRAINT fk_answer_field FOREIGN KEY (field_id) REFERENCES public.form_fields(id) ON DELETE CASCADE;


--
-- Name: answers fk_answer_option; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.answers
    ADD CONSTRAINT fk_answer_option FOREIGN KEY (answer_option_id) REFERENCES public.field_options(id) ON DELETE SET NULL;


--
-- Name: answers fk_answer_submission; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.answers
    ADD CONSTRAINT fk_answer_submission FOREIGN KEY (submission_id) REFERENCES public.submissions(id) ON DELETE CASCADE;


--
-- Name: form_collaborators fk_collaborator_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_collaborators
    ADD CONSTRAINT fk_collaborator_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: form_collaborators fk_collaborator_inviter; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_collaborators
    ADD CONSTRAINT fk_collaborator_inviter FOREIGN KEY (invited_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: form_collaborators fk_collaborator_user; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_collaborators
    ADD CONSTRAINT fk_collaborator_user FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: form_fields fk_field_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_fields
    ADD CONSTRAINT fk_field_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: folders fk_folder_admin; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.folders
    ADD CONSTRAINT fk_folder_admin FOREIGN KEY (admin_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: folders fk_folder_parent; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.folders
    ADD CONSTRAINT fk_folder_parent FOREIGN KEY (parent_folder_id) REFERENCES public.folders(id) ON DELETE CASCADE;


--
-- Name: forms fk_form_admin; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms
    ADD CONSTRAINT fk_form_admin FOREIGN KEY (admin_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: forms fk_form_folder; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms
    ADD CONSTRAINT fk_form_folder FOREIGN KEY (folder_id) REFERENCES public.folders(id) ON DELETE SET NULL;


--
-- Name: forms fk_form_organization; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.forms
    ADD CONSTRAINT fk_form_organization FOREIGN KEY (organization_id) REFERENCES public.organizations(id) ON DELETE SET NULL;


--
-- Name: ai_model_runs fk_model_run_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.ai_model_runs
    ADD CONSTRAINT fk_model_run_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: form_opens fk_open_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_opens
    ADD CONSTRAINT fk_open_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: form_opens fk_open_user; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.form_opens
    ADD CONSTRAINT fk_open_user FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: field_options fk_option_field; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.field_options
    ADD CONSTRAINT fk_option_field FOREIGN KEY (field_id) REFERENCES public.form_fields(id) ON DELETE CASCADE;


--
-- Name: points fk_point_answer; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.points
    ADD CONSTRAINT fk_point_answer FOREIGN KEY (answer_id) REFERENCES public.answers(id) ON DELETE CASCADE;


--
-- Name: points fk_point_topic; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.points
    ADD CONSTRAINT fk_point_topic FOREIGN KEY (canonical_topic_id) REFERENCES public.canonical_topics(id) ON DELETE SET NULL;


--
-- Name: submissions fk_submission_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.submissions
    ADD CONSTRAINT fk_submission_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: submissions fk_submission_user; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.submissions
    ADD CONSTRAINT fk_submission_user FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- Name: canonical_topics fk_topic_form; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.canonical_topics
    ADD CONSTRAINT fk_topic_form FOREIGN KEY (form_id) REFERENCES public.forms(id) ON DELETE CASCADE;


--
-- Name: users fk_user_organization; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT fk_user_organization FOREIGN KEY (organization_id) REFERENCES public.organizations(id) ON DELETE SET NULL;


--
-- Name: points points_violation_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: gnp
--

ALTER TABLE ONLY public.points
    ADD CONSTRAINT points_violation_reviewed_by_fkey FOREIGN KEY (violation_reviewed_by) REFERENCES public.users(id) ON DELETE SET NULL;


--
-- PostgreSQL database dump complete
--

\unrestrict xz2yKPfo87AsCQMM6yqTP7Tky1JCRNyV1Uf9wJXhomP4F6TUFglrsV1v74CCXkV

