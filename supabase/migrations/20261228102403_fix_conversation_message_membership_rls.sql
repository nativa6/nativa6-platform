-- Restrict private conversation messages to members of the exact conversation.
-- Fixes a tautological predicate (cm.conversation_id = cm.conversation_id).
-- Existing message rows are preserved.

DROP POLICY IF EXISTS "conversation messages visible to members" ON public.conversation_messages;
DROP POLICY IF EXISTS "members send conversation messages" ON public.conversation_messages;

CREATE POLICY "conversation messages visible to members"
ON public.conversation_messages
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.conversation_members AS cm
    WHERE cm.conversation_id = conversation_messages.conversation_id
      AND cm.user_id = (SELECT auth.uid())
  )
);

CREATE POLICY "members send conversation messages"
ON public.conversation_messages
FOR INSERT
TO authenticated
WITH CHECK (
  sender_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.conversation_members AS cm
    WHERE cm.conversation_id = conversation_messages.conversation_id
      AND cm.user_id = (SELECT auth.uid())
  )
);
