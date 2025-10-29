import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/task.dart';
import '../../domain/repositories/tasks_repository.dart';
import '../../data/repositories/tasks_repository_impl.dart';
import '../../data/datasources/tasks_remote_datasource.dart';
import '../../../../core/network/dio_client.dart';

// Providers for dependency injection
final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient();
});

final tasksRemoteDataSourceProvider = Provider<TasksRemoteDataSource>((ref) {
  return TasksRemoteDataSource(ref.watch(dioClientProvider));
});

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  return TasksRepositoryImpl(ref.watch(tasksRemoteDataSourceProvider));
});

// State provider for tasks
class TasksNotifier extends StateNotifier<AsyncValue<List<Task>>> {
  final TasksRepository _repository;
  final List<Task> _localCreatedTasks = []; // Cache for locally created tasks
  static const String _storageKey = 'local_created_tasks';

  TasksNotifier(this._repository) : super(const AsyncValue.loading()) {
    _init();
  }

  // Initialize: load local tasks first, then load from API
  Future<void> _init() async {
    await _loadLocalTasks();
    await loadTasks();
  }

  // Load locally created tasks from SharedPreferences
  Future<void> _loadLocalTasks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);
      
      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(jsonString);
        _localCreatedTasks.clear();
        _localCreatedTasks.addAll(
          jsonList.map((json) => Task.fromMap(json as Map<String, dynamic>)).toList(),
        );
        print('✅ Loaded ${_localCreatedTasks.length} local tasks from storage');
      }
    } catch (e) {
      // If loading fails, just continue with empty cache
      print('⚠️ Error loading local tasks: $e');
    }
  }

  // Save locally created tasks to SharedPreferences
  Future<void> _saveLocalTasks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = json.encode(
        _localCreatedTasks.map((task) => task.toMap()).toList(),
      );
      await prefs.setString(_storageKey, jsonString);
      print('💾 Saved ${_localCreatedTasks.length} local tasks to storage');
    } catch (e) {
      print('⚠️ Error saving local tasks: $e');
    }
  }

  Future<void> loadTasks() async {
    state = const AsyncValue.loading();
    try {
      final tasks = await _repository.getAllTasks();
      // Combine local created tasks with API tasks
      final allTasks = [..._localCreatedTasks, ...tasks];
      state = AsyncValue.data(allTasks);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> createTask(String title, String description) async {
    try {
      final newTask = Task(
        title: title,
        description: description,
        completed: false,
      );
      
      // Create task on API (JSONPlaceholder returns task with ID)
      final createdTask = await _repository.createTask(newTask);
      print('📝 Created task with ID: ${createdTask.id}');
      
      // Add to local cache so it persists across refreshes
      _localCreatedTasks.insert(0, createdTask);
      print('📋 Local cache now has ${_localCreatedTasks.length} tasks');
      
      // Save to persistent storage
      await _saveLocalTasks();
      
      // Add the new task to the beginning of the current list
      state.whenData((currentTasks) {
        final updatedTasks = [createdTask, ...currentTasks];
        state = AsyncValue.data(updatedTasks);
      });
    } catch (e) {
      print('❌ Error creating task: $e');
      rethrow;
    }
  }

  Future<Task> getTaskDetails(int taskId) async {
    print('🔍 Looking for task with ID: $taskId');
    print('📋 Local cache has ${_localCreatedTasks.length} tasks: ${_localCreatedTasks.map((t) => t.id).toList()}');
    
    // First check if it's a locally created task
    final localTask = _localCreatedTasks.where((t) => t.id == taskId).firstOrNull;
    if (localTask != null) {
      print('✅ Found task in local cache');
      return localTask;
    }
    
    // If not local, fetch from API
    print('🌐 Task not in cache, fetching from API');
    return await _repository.getTaskDetails(taskId);
  }

  // Toggle task completion status
  Future<void> toggleTaskCompletion(int taskId) async {
    print('🔄 Toggling completion for task ID: $taskId');
    
    // Check if it's a local task
    final localTaskIndex = _localCreatedTasks.indexWhere((t) => t.id == taskId);
    if (localTaskIndex != -1) {
      // Update local task
      final task = _localCreatedTasks[localTaskIndex];
      final updatedTask = task.copyWith(completed: !task.completed);
      _localCreatedTasks[localTaskIndex] = updatedTask;
      
      // Save to persistent storage
      await _saveLocalTasks();
      
      // Update state
      await loadTasks();
      print('✅ Local task completion toggled');
    } else {
      // For API tasks, just update the UI state (won't persist on API)
      state.whenData((currentTasks) {
        final updatedTasks = currentTasks.map((task) {
          if (task.id == taskId) {
            return task.copyWith(completed: !task.completed);
          }
          return task;
        }).toList();
        state = AsyncValue.data(updatedTasks);
      });
      print('✅ API task completion toggled (local only)');
    }
  }

  // Delete task
  Future<void> deleteTask(int taskId) async {
    print('🗑️ Deleting task ID: $taskId');
    
    // Check if it's a local task
    final localTaskIndex = _localCreatedTasks.indexWhere((t) => t.id == taskId);
    if (localTaskIndex != -1) {
      // Remove from local cache
      _localCreatedTasks.removeAt(localTaskIndex);
      
      // Save to persistent storage
      await _saveLocalTasks();
      
      // Update state
      await loadTasks();
      print('✅ Local task deleted');
    } else {
      // For API tasks, just remove from UI state (won't delete from API)
      state.whenData((currentTasks) {
        final updatedTasks = currentTasks.where((task) => task.id != taskId).toList();
        state = AsyncValue.data(updatedTasks);
      });
      print('✅ API task removed from view (not deleted from API)');
    }
  }

  // Update task
  Future<void> updateTask(int taskId, String title, String description) async {
    print('✏️ Updating task ID: $taskId');
    
    try {
      // Check if it's a local task
      final localTaskIndex = _localCreatedTasks.indexWhere((t) => t.id == taskId);
      if (localTaskIndex != -1) {
        // Update local task
        final task = _localCreatedTasks[localTaskIndex];
        final updatedTask = task.copyWith(
          title: title,
          description: description,
        );
        _localCreatedTasks[localTaskIndex] = updatedTask;
        
        // Save to persistent storage
        await _saveLocalTasks();
        
        // Update state
        await loadTasks();
        print('✅ Local task updated');
      } else {
        // For API tasks, update via API
        final task = await _repository.getTaskDetails(taskId);
        final updatedTask = await _repository.updateTask(
          taskId,
          task.copyWith(
            title: title,
            description: description,
          ),
        );
        
        // Update state
        state.whenData((currentTasks) {
          final updatedTasks = currentTasks.map((t) {
            if (t.id == taskId) {
              return updatedTask;
            }
            return t;
          }).toList();
          state = AsyncValue.data(updatedTasks);
        });
        print('✅ API task updated');
      }
    } catch (e) {
      print('❌ Error updating task: $e');
      rethrow;
    }
  }
}

final tasksProvider = StateNotifierProvider<TasksNotifier, AsyncValue<List<Task>>>((ref) {
  return TasksNotifier(ref.watch(tasksRepositoryProvider));
});
