-- Functions and triggers that schema.ts cannot express, so `bun run push` never creates them.
-- Apply after push with `bun run db:triggers`. Safe to run again: everything is replaced.

SET client_min_messages = warning; -- hide "does not exist, skipping" notices from DROP ... IF EXISTS

-- ---------------------------------------------------------------------
-- updated_at: keep current on every UPDATE
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION set_updated_at_unless_placement() RETURNS trigger AS $$
BEGIN
  -- Reordering or moving between folders isn't editing: keep the date.
  IF (to_jsonb(NEW) - 'sort_order' - 'folder_id' - 'parent_folder_id' - 'updated_at')
   = (to_jsonb(OLD) - 'sort_order' - 'folder_id' - 'parent_folder_id' - 'updated_at') THEN
    NEW.updated_at := OLD.updated_at;
  ELSE
    NEW.updated_at := now();
  END IF;
  RETURN NEW;
END $$ LANGUAGE plpgsql;

DO $$
DECLARE
  t text;
BEGIN
  FOREACH t IN ARRAY ARRAY[
    'organizations', 'users', 'form_allowed_users', 'form_fields', 'field_options',
    'submissions', 'answers', 'canonical_topics', 'points', 'ai_model_runs', 'form_collaborators'
  ] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_updated_at ON %1$I', t);
    EXECUTE format('CREATE TRIGGER trg_%1$s_updated_at BEFORE UPDATE ON %1$I
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at()', t);
  END LOOP;

  FOREACH t IN ARRAY ARRAY['folders', 'forms'] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%1$s_updated_at ON %1$I', t);
    EXECUTE format('CREATE TRIGGER trg_%1$s_updated_at BEFORE UPDATE ON %1$I
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at_unless_placement()', t);
  END LOOP;
END $$;

-- ---------------------------------------------------------------------
-- Live dashboard: one channel, read by src/lib/formEvents.ts
-- Payload: {"formId": 42, "kind": "response" | "analysis" | "form"}
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION notify_form_event() RETURNS trigger
LANGUAGE plpgsql AS $$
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

-- New response
DROP TRIGGER IF EXISTS trg_submissions_notify ON submissions;
CREATE TRIGGER trg_submissions_notify
  AFTER INSERT ON submissions
  FOR EACH ROW EXECUTE FUNCTION notify_form_event();

-- gnp-ai finished a run (it writes one ai_model_runs row per run)
DROP TRIGGER IF EXISTS trg_ai_runs_notify ON ai_model_runs;
CREATE TRIGGER trg_ai_runs_notify
  AFTER INSERT ON ai_model_runs
  FOR EACH ROW EXECUTE FUNCTION notify_form_event();

-- Form edited / opened / closed
DROP TRIGGER IF EXISTS trg_forms_notify ON forms;
CREATE TRIGGER trg_forms_notify
  AFTER UPDATE ON forms
  FOR EACH ROW EXECUTE FUNCTION notify_form_event();

-- ---------------------------------------------------------------------
-- A point whose topic is deleted (fk_point_topic SET NULL) becomes
-- uncategorised, so chk_status_topic still holds.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION points_unassign_on_topic_removed() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.canonical_topic_id IS NULL AND NEW.processing_status = 'assigned' THEN
    NEW.processing_status := 'unknown';
    NEW.assignment_confidence := NULL;
  END IF;
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS trg_points_unassign_on_topic_removed ON points;
CREATE TRIGGER trg_points_unassign_on_topic_removed
  BEFORE UPDATE OF canonical_topic_id ON points
  FOR EACH ROW EXECUTE FUNCTION points_unassign_on_topic_removed();
