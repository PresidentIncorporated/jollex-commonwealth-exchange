import { rpc } from '$lib/server/bank';
import { consoleActions } from '$lib/server/consoleActions';
import type { Queues } from '$lib/bank/types';
import type { PageServerLoad } from './$types';

export const load: PageServerLoad = async ({ locals }) => ({ queues: await rpc<Queues>(locals, 'cb_queues', {}) });

export const actions = { requestDecide: consoleActions.requestDecide, flagResolve: consoleActions.flagResolve };
