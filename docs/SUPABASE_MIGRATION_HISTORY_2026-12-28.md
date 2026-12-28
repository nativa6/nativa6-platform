# Histórico remoto de migrações Supabase — 28/12/2026

O projeto ativo `gxjtqltkcfmuerngucba` apresentou 35 versões registradas. Esta lista foi lida diretamente do histórico do Supabase; não executar novamente versões já registradas.

| Versão | Nome |
|---|---|
| 20260815172504 | initial_platform_schema |
| 20260815172517 | harden_function_permissions |
| 20261227164748 | harden_rls_permissions_and_indexes |
| 20261227164808 | lock_room_roles_and_message_types |
| 20261227164823 | lock_wallet_mutations_to_backend |
| 20261227180128 | profile_details_avatar_storage |
| 20261227180840 | secure_public_profile_rpc |
| 20261227185515 | public_profile_ids_post_and_room_media |
| 20261227185931 | add_post_media_and_room_cover_columns |
| 20261227210257 | personal_voice_rooms_seats_rankings |
| 20261227210431 | voice_presence_lifecycle |
| 20261227210457 | room_mic_and_gift_contributions |
| 20261227210657 | room_owner_invites |
| 20261227212547 | room_password_admin_moderation_and_single_room |
| 20261227212720 | room_password_privileges_and_mic_moderation |
| 20261227212838 | require_room_password_each_entry_and_hard_mute |
| 20261227212953 | protect_room_password_hash_and_rpc_grants |
| 20261227220757 | room_seat_locking_and_thirty_chairs |
| 20261227220827 | grant_room_locked_seats_read |
| 20261227223951 | room_games_multiplayer_tic_tac_toe |
| 20261227224004 | fix_room_game_board_empty_cell_count |
| 20261227224108 | harden_room_game_leave_and_active_membership |
| 20261228102403 | fix_conversation_message_membership_rls |
| 20261228102615 | restrict_room_games_to_implemented_modes |
| 20261228104107 | harden_anon_grants_and_room_game_exit |
| 20261228104217 | enable_safe_self_gifting |
| 20261228104413 | enforce_profile_and_direct_message_privacy |
| 20261228125452 | official_admin_cosmetics_private_chat_security |
| 20261228125608 | enforce_single_official_admin |
| 20261228202530 | fix_direct_message_realtime_and_last_message |
| 20261228212144 | index_uncovered_foreign_keys |
| 20261228222515 | public_android_update_config |
| 20261228224012 | remote_cosmetic_publishing_and_assets |
| 20261228224201 | consolidate_cosmetic_and_settings_rls_policies |
| 20261228224626 | consolidate_remaining_select_rls_policies |

## Observações de sincronização

- Os arquivos-fonte originais das versões `20261227220827`, `20261228125452` e `20261228125608` não estavam presentes na branch principal nem na branch antiga consultada. Não foram inventados; recuperar/exportar essas fontes é uma tarefa de reconciliação separada.
- `20261228230000_room_followers_and_voice_seats.sql` estava no repositório, mas não no histórico remoto. Como redefine funções de sala já existentes, foi arquivado fora de `supabase/migrations` para evitar downgrade acidental.
- A migração de cosméticos e a de políticas foram nomeadas com as versões que o Supabase efetivamente registrou.
