// SPDX-License-Identifier: GPL-2.0-only
/*
 * Copyright (C) 2026 \xx
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License version 2 as
 * published by the Free Software Foundation.
 *
 */

#pragma once

#define MIN_APP_PROCESS_UID      10000
#define MIN_ISOLATED_PROCESS_UID 90000

static const int AID_USER_OFFSET = 100000;

/* (uid_t)-1 is unmappable; unlike an isolated UID, it cannot own tasks. */
#define HIDDEN_PRIORITY_UID (-1)

#ifdef TIF_SECCOMP
#define is_seccomp_enabled() test_thread_flag(TIF_SECCOMP)
#else
#define is_seccomp_enabled() (!!current->seccomp.mode)
#endif

#ifdef MODULE
static uintptr_t init_ns_ksym_p __read_mostly = 0x0;
static __always_inline struct user_namespace *init_ns_p(void)
{
	return (struct user_namespace *)init_ns_ksym_p;
}
static int resolve_init_user_ns(void)
{ 
	init_ns_ksym_p = (uintptr_t)kallsyms_lookup_name("init_user_ns");
	if (!init_ns_ksym_p)
		return -ENOENT;
	return 0;
}
#else
#define init_ns_p() ({ &init_user_ns; })
static int resolve_init_user_ns(void) { return 0; }
#endif

static __always_inline bool getpriority_should_swap(int who)
{
	/*
	 * Previously gated on is_seccomp_enabled(): plain getpriority(PRIO_USER)
	 * enumeration probes (no seccomp filter installed) slipped through and
	 * could still map running app UIDs to package associations. Filtering is
	 * gated below on cuid==who, so normal kernel find_user paths (current
	 * task's own uid) are unaffected; only deliberate cross-app PRIO_USER
	 * queries are swapped, regardless of seccomp state.
	 */

	// only filter appuid calls
	int cuid = current_uid().val;
	if (unlikely(cuid < MIN_APP_PROCESS_UID || who < MIN_APP_PROCESS_UID))
		return false;

	if (unlikely(cuid >= AID_USER_OFFSET))
		cuid %= AID_USER_OFFSET;

	// convert all isolated processes to appuids
	if (unlikely(cuid >= MIN_ISOLATED_PROCESS_UID))
	{
		struct user_namespace *ns = current_cred()->user_ns;
		if (ns && ns != init_ns_p())
		{
			kuid_t host_kuid = make_kuid(ns, 0);
			if (uid_valid(host_kuid))
				cuid = from_kuid(init_ns_p(), host_kuid);
		}
	}

	if (unlikely(who >= MIN_ISOLATED_PROCESS_UID))
	{
		struct user_namespace *ns = current_cred()->user_ns;
		if (ns && ns != init_ns_p())
		{
			kuid_t host_kuid = make_kuid(ns, 0);
			if (uid_valid(host_kuid))
				who = from_kuid(init_ns_p(), host_kuid);
		}
	}

	if (unlikely(who >= AID_USER_OFFSET))
	    who %= AID_USER_OFFSET;

	if (likely(cuid == who))
		return false;

	return true;
}

