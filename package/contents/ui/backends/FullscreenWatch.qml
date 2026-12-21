// Is the active window full screen? Loaded through a Loader.
import QtQuick
import org.kde.taskmanager as TaskManager

Item {
    id: fw
    property bool fullscreen: false
    function read() {
        const t = tasks.activeTask;
        fullscreen = t.valid && tasks.data(t, TaskManager.AbstractTasksModel.IsFullScreen) === true;
    }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: fw.read()
        onDataChanged: fw.read()
    }
    Component.onCompleted: read()
}
