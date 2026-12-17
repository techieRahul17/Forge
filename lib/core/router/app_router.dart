import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../layout/responsive.dart';

import '../../data/models/nutrition.dart';
import '../../data/models/workout.dart';
import '../../features/activity/presentation/activity_detail_screen.dart';
import '../../features/activity/presentation/activity_screen.dart';
import '../../features/activity/presentation/live_activity_screen.dart';
import '../../features/auth/presentation/sign_in_screen.dart';
import '../../features/arena/presentation/arena_detail_screen.dart';
import '../../features/arena/presentation/arena_screen.dart';
import '../../features/arena/presentation/ladder_screen.dart';
import '../../features/coach/presentation/coach_screen.dart';
import '../../features/body/presentation/body_screen.dart';
import '../../features/devices/presentation/devices_screen.dart';
import '../../features/diet/presentation/diet_screen.dart';
import '../../features/diet/presentation/food_search_screen.dart';
import '../../features/diet/presentation/meal_scan_screen.dart';
import '../../features/home/presentation/app_shell.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/reminders_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/rewards/presentation/rewards_screen.dart';
import '../../features/social/presentation/chat_screen.dart';
import '../../features/social/presentation/friends_screen.dart';
import '../../features/social/presentation/social_screen.dart';
import '../../features/workout/presentation/active_workout_screen.dart';
import '../../features/workout/presentation/exercise_detail_screen.dart';
import '../../features/workout/presentation/exercise_picker_screen.dart';
import '../../features/workout/presentation/follow_along_screen.dart';
import '../../features/workout/presentation/home_workout_screen.dart';
import '../../features/workout/presentation/home_workouts_screen.dart';
import '../../features/workout/presentation/routine_editor_screen.dart';
import '../../features/workout/presentation/week_planner_screen.dart';
import '../../features/workout/presentation/skills_screen.dart';
import '../../features/workout/presentation/workout_builder_screen.dart';
import '../../features/workout/presentation/workout_complete_screen.dart';
import '../../features/workout/presentation/workout_screen.dart';

/// Route names, so no screen has to hardcode a path string.
abstract final class Routes {
  static const splash = '/';
  static const signIn = '/sign-in';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const workout = '/workout';
  static const diet = '/diet';
  static const arena = '/arena';
  static const progress = '/progress';

  static const activeWorkout = '/active-workout';
  static const followAlong = '/follow-along';
  static const workoutComplete = '/workout-complete';
  static const routineEditor = '/routine';
  static const exercisePicker = '/exercises';
  static const foodSearch = '/food-search';
  static const mealScan = '/meal-scan';
  static const coach = '/coach';
  static const social = '/social';
  static const chat = '/chat';
  static const friends = '/friends';
  static const profile = '/profile';
  static const reminders = '/reminders';
  static const ladder = '/ladder';
  static const rewards = '/rewards';
  static const weekPlanner = '/week';
  static const library = '/library';
  static const homeLibrary = '/library?home=1';
  static const exerciseDetail = '/exercise';
  static const homeWorkouts = '/home-workouts';
  static const homePlan = '/home-plan';
  static const devices = '/devices';
  static const body = '/body';
  static const builder = '/build-workout';
  static const skills = '/skills';
  static const cheats = '/rewards?tab=cheats';
  static const activity = '/activity';
  static const liveActivity = '/activity/live';

  static String arenaDetail(String id) => '$arena/$id';
  static String routine(String id) => '$routineEditor/$id';
  static String chatThread(String id) => '$chat/$id';
  static String homeWorkout(String id) => '$homeWorkouts/$id';
  static String plan(String id) => '$homePlan/$id';
  static String activityDetail(String id, {bool fresh = false}) =>
      '$activity/$id${fresh ? '?fresh=1' : ''}';
  static String exercise(String id) => '$exerciseDetail/$id';
}

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.splash,
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: SplashScreen()),
      ),
      GoRoute(
        path: Routes.signIn,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: SignInScreen()),
      ),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: OnboardingScreen()),
      ),

      // The five bottom-nav tabs keep independent navigation stacks.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.workout, builder: (_, _) => const WorkoutScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.diet, builder: (_, _) => const DietScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.arena,
                builder: (_, _) => const ArenaScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        ArenaDetailScreen(challengeId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.progress, builder: (_, _) => const ProgressScreen())],
          ),
        ],
      ),

      // Full-screen flows, pushed above the shell.
      GoRoute(
        path: Routes.activeWorkout,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const ActiveWorkoutScreen()),
      ),
      // Edge to edge at every size: it is meant to be read from the floor.
      GoRoute(
        path: Routes.followAlong,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const FollowAlongScreen(),
      ),
      GoRoute(
        path: Routes.workoutComplete,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: WorkoutCompleteScreen(session: state.extra! as WorkoutSession),
        ),
      ),
      GoRoute(
        path: '${Routes.routineEditor}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: RoutineEditorScreen(routineId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.exercisePicker,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const ExercisePickerScreen()),
      ),
      GoRoute(
        path: Routes.library,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          child: ExerciseLibraryScreen(homeOnly: state.uri.queryParameters['home'] == '1'),
        ),
      ),
      GoRoute(
        path: '${Routes.exerciseDetail}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          child: ExerciseDetailScreen(
            exerciseId: state.pathParameters['id']!,
            selectable: state.extra as bool? ?? false,
          ),
        ),
      ),
      GoRoute(
        path: Routes.mealScan,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: MealScanScreen(slot: state.extra as MealSlot? ?? MealSlotX.at(DateTime.now())),
        ),
      ),
      GoRoute(
        path: Routes.foodSearch,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: FoodSearchScreen(slot: state.extra as MealSlot? ?? MealSlot.breakfast),
        ),
      ),
      GoRoute(
        path: Routes.coach,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const CoachScreen()),
      ),
      GoRoute(
        path: Routes.social,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const SocialScreen()),
      ),
      GoRoute(
        path: Routes.friends,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const FriendsScreen()),
      ),
      GoRoute(
        path: '${Routes.chat}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: ChatScreen(threadId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.profile,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const ProfileScreen()),
      ),
      GoRoute(
        path: Routes.reminders,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            ResponsiveFrame(maxWidth: Breakpoints.focused, child: const RemindersScreen()),
      ),
      GoRoute(
        path: Routes.ladder,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const LadderScreen()),
      ),
      GoRoute(
        path: Routes.rewards,
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          child: RewardsScreen(
            key: state.pageKey,
            cheats: state.uri.queryParameters['tab'] == 'cheats',
          ),
        ),
      ),
      GoRoute(
        path: Routes.homeWorkouts,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const ResponsiveFrame(child: HomeWorkoutsScreen()),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootKey,
            builder: (_, state) => ResponsiveFrame(
              maxWidth: Breakpoints.focused,
              child: HomeWorkoutScreen(workoutId: state.pathParameters['id']!),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '${Routes.homePlan}/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => ResponsiveFrame(
          maxWidth: Breakpoints.focused,
          child: HomePlanScreen(planId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.skills,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const ResponsiveFrame(child: SkillsScreen()),
      ),
      GoRoute(
        path: Routes.builder,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: WorkoutBuilderScreen()),
      ),
      GoRoute(
        path: Routes.activity,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const ResponsiveFrame(child: ActivityScreen()),
        routes: [
          // Edge to edge: the map wants every pixel.
          GoRoute(
            path: 'live',
            parentNavigatorKey: _rootKey,
            builder: (_, _) => const LiveActivityScreen(),
          ),
          GoRoute(
            path: ':id',
            parentNavigatorKey: _rootKey,
            builder: (_, state) => ResponsiveFrame(
              maxWidth: Breakpoints.focused,
              child: ActivityDetailScreen(
                id: state.pathParameters['id']!,
                fresh: state.uri.queryParameters['fresh'] == '1',
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.body,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: BodyScreen()),
      ),
      GoRoute(
        path: Routes.devices,
        parentNavigatorKey: _rootKey,
        builder: (_, _) =>
            const ResponsiveFrame(maxWidth: Breakpoints.focused, child: DevicesScreen()),
      ),
      GoRoute(
        path: Routes.weekPlanner,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => ResponsiveFrame(child: const WeekPlannerScreen()),
      ),
    ],
  );
});
