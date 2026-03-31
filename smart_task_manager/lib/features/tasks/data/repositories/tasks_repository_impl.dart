import '../../domain/entities/task.dart';
import '../../domain/repositories/tasks_repository.dart';
import '../datasources/tasks_remote_datasource.dart';
import '../models/task_model.dart';
import '../../../../core/network/network_exceptions.dart';

class TasksRepositoryImpl implements TasksRepository {
  final TasksRemoteDataSource _remoteDataSource;
  
  TasksRepositoryImpl(this._remoteDataSource);
  
  @override
  Future<Task> createTask(Task task) async {
    try {
      final taskModel = await _remoteDataSource.createTask(
        TaskModel(
          title: task.title,
          description: task.description,
          completed: task.completed,
        ),
      );
      return Task(
        id: taskModel.id,
        title: taskModel.title,
        description: taskModel.description,
        completed: taskModel.completed,
      );
    } on NetworkException {
      rethrow;
    } catch (e) {
      throw NetworkException('Failed to create task: $e');
    }
  }
  
  @override
  Future<Task> getTaskDetails(int taskId) async {
    try {
      final taskModel = await _remoteDataSource.getTaskDetails(taskId);
      return Task(
        id: taskModel.id,
        title: taskModel.title,
        description: taskModel.description,
        completed: taskModel.completed,
      );
    } on NetworkException {
      rethrow;
    } catch (e) {
      throw NetworkException('Failed to fetch task: $e');
    }
  }

  @override
  Future<List<Task>> getAllTasks() async {
    try {
      final taskModels = await _remoteDataSource.getAllTasks();
      return taskModels
          .map((model) => Task(
                id: model.id,
                title: model.title,
                description: model.description,
                completed: model.completed,
              ))
          .toList();
    } on NetworkException {
      rethrow;
    } catch (e) {
      throw NetworkException('Failed to fetch tasks: $e');
    }
  }

  @override
  Future<Task> updateTask(int taskId, Task task) async {
    try {
      final taskModel = await _remoteDataSource.updateTask(
        taskId,
        TaskModel(
          id: taskId,
          title: task.title,
          description: task.description,
          completed: task.completed,
        ),
      );
      return Task(
        id: taskModel.id,
        title: taskModel.title,
        description: taskModel.description,
        completed: taskModel.completed,
      );
    } on NetworkException {
      rethrow;
    } catch (e) {
      throw NetworkException('Failed to update task: $e');
    }
  }
}
