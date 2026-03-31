import '../../../../core/network/dio_client.dart';
import '../models/task_model.dart';

class TasksRemoteDataSource {
  final DioClient _dioClient;
  
  TasksRemoteDataSource(this._dioClient);
  
  // POST: Create a new task
  Future<TaskModel> createTask(TaskModel task) async {
    final response = await _dioClient.post(
      '/posts', // JSONPlaceholder endpoint
      data: task.toJson(),
    );
    return TaskModel.fromJson(response.data);
  }
  
  // GET: Fetch task details
  Future<TaskModel> getTaskDetails(int taskId) async {
    final response = await _dioClient.get('/posts/$taskId');
    return TaskModel.fromJson(response.data);
  }
  
  // GET: Fetch all tasks (limited to first 10 for better UX)
  Future<List<TaskModel>> getAllTasks() async {
    final response = await _dioClient.get('/posts');
    return (response.data as List)
        .take(10) // Only take first 10 tasks to avoid clutter
        .map((json) => TaskModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  // PUT: Update an existing task
  Future<TaskModel> updateTask(int taskId, TaskModel task) async {
    final response = await _dioClient.put(
      '/posts/$taskId',
      data: task.toJson(),
    );
    return TaskModel.fromJson(response.data);
  }
}
