package app.artape

import android.app.Activity
import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.opengl.GLSurfaceView
import android.opengl.Matrix
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.View
import com.google.ar.core.Config
import com.google.ar.core.Coordinates2d
import com.google.ar.core.DepthPoint
import com.google.ar.core.Frame
import com.google.ar.core.HitResult
import com.google.ar.core.Plane
import com.google.ar.core.Point
import com.google.ar.core.Session
import com.google.ar.core.TrackingState
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.util.concurrent.atomic.AtomicReference
import javax.microedition.khronos.egl.EGLConfig
import javax.microedition.khronos.opengles.GL10

private const val TAG = "artape"

class ArViewFactory(
    private val activity: Activity,
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        ArMeasureView(activity, messenger, viewId)
}

/**
 * Shows the camera and reports the surface point under the centre of the view.
 * Points and lines are drawn by Flutter from the matrix sent with each frame.
 */
private class ArMeasureView(
    private val activity: Activity,
    messenger: BinaryMessenger,
    id: Int,
) : PlatformView, GLSurfaceView.Renderer, Application.ActivityLifecycleCallbacks {
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "app.artape/ar_view_$id")
    private val glView = GLSurfaceView(activity)
    private val background = CameraBackground()
    private val pendingSnapshot = AtomicReference<MethodChannel.Result?>()
    private var session: Session? = null
    private var running = false
    private var disposed = false

    @Volatile private var width = 0

    @Volatile private var height = 0

    @Volatile private var geometryChanged = false
    private var lastSent = 0L

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "snapshot") {
                result.notImplemented()
            } else if (!running) {
                result.success(null)
            } else {
                pendingSnapshot.getAndSet(result)?.success(null)
            }
        }
        glView.preserveEGLContextOnPause = true
        glView.setEGLContextClientVersion(2)
        glView.setRenderer(this)
        try {
            session = Session(activity).also { created ->
                val config = Config(created)
                config.planeFindingMode = Config.PlaneFindingMode.HORIZONTAL_AND_VERTICAL
                config.updateMode = Config.UpdateMode.LATEST_CAMERA_IMAGE
                config.focusMode = Config.FocusMode.AUTO
                if (created.isDepthModeSupported(Config.DepthMode.AUTOMATIC)) {
                    config.depthMode = Config.DepthMode.AUTOMATIC
                }
                created.configure(config)
            }
        } catch (e: Exception) {
            fail(e)
        }
        activity.application.registerActivityLifecycleCallbacks(this)
        resume()
    }

    override fun getView(): View = glView

    override fun dispose() {
        disposed = true
        activity.application.unregisterActivityLifecycleCallbacks(this)
        pause()
        // Also stops the GL thread when the session never resumed.
        glView.onPause()
        channel.setMethodCallHandler(null)
        session?.close()
        session = null
    }

    private fun resume() {
        val current = session ?: return
        if (running || disposed) return
        try {
            current.resume()
            running = true
            geometryChanged = true
            glView.onResume()
        } catch (e: Exception) {
            fail(e)
        }
    }

    private fun pause() {
        if (!running) return
        running = false
        // Stops the GL thread before the session, so no frame is drawn in between.
        glView.onPause()
        session?.pause()
        pendingSnapshot.getAndSet(null)?.success(null)
    }

    private fun fail(e: Exception) {
        Log.e(TAG, "AR failed", e)
        main.post { if (!disposed) channel.invokeMethod("error", e.javaClass.simpleName) }
    }

    override fun onSurfaceCreated(gl: GL10?, config: EGLConfig?) {
        GLES20.glClearColor(0f, 0f, 0f, 1f)
        background.create()
    }

    override fun onSurfaceChanged(gl: GL10?, newWidth: Int, newHeight: Int) {
        width = newWidth
        height = newHeight
        geometryChanged = true
        GLES20.glViewport(0, 0, newWidth, newHeight)
    }

    override fun onDrawFrame(gl: GL10?) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT or GLES20.GL_DEPTH_BUFFER_BIT)
        val current = session ?: return
        if (width == 0 || height == 0) return
        try {
            if (geometryChanged) {
                current.setDisplayGeometry(glView.display?.rotation ?: 0, width, height)
            }
            current.setCameraTextureName(background.texture)
            val frame = current.update()
            background.draw(frame, geometryChanged)
            geometryChanged = false
            if (frame.timestamp == 0L) return
            pendingSnapshot.getAndSet(null)?.let {
                try {
                    capture(it)
                } catch (e: Throwable) {
                    // Every call needs an answer, or saving would wait forever.
                    Log.w(TAG, "snapshot failed", e)
                    main.post { it.success(null) }
                }
            }
            send(frame)
        } catch (e: Exception) {
            Log.w(TAG, "frame skipped", e)
        }
    }

    private fun send(frame: Frame) {
        // About 30 updates a second are enough for the overlay.
        if (frame.timestamp - lastSent < 30_000_000L) return
        lastSent = frame.timestamp
        val camera = frame.camera
        val tracking = camera.trackingState == TrackingState.TRACKING
        val message = HashMap<String, Any>()
        message["tracking"] = tracking
        if (tracking) {
            val projection = FloatArray(16)
            val view = FloatArray(16)
            val combined = FloatArray(16)
            camera.getProjectionMatrix(projection, 0, 0.001f, 100f)
            camera.getViewMatrix(view, 0)
            Matrix.multiplyMM(combined, 0, projection, 0, view, 0)
            message["matrix"] = combined.map { it.toDouble() }
            hitAtCentre(frame)?.let { hit ->
                val pose = hit.hitPose
                message["hit"] = listOf(pose.tx().toDouble(), pose.ty().toDouble(), pose.tz().toDouble())
            }
        }
        main.post { if (!disposed) channel.invokeMethod("frame", message) }
    }

    /** A detected plane is preferred; otherwise depth or a surface feature point. */
    private fun hitAtCentre(frame: Frame): HitResult? {
        val hits = frame.hitTest(width / 2f, height / 2f)
        return hits.firstOrNull {
            val trackable = it.trackable
            trackable is Plane && trackable.isPoseInPolygon(it.hitPose)
        } ?: hits.firstOrNull {
            val trackable = it.trackable
            trackable is DepthPoint ||
                (trackable is Point &&
                    trackable.orientationMode == Point.OrientationMode.ESTIMATED_SURFACE_NORMAL)
        }
    }

    private fun capture(result: MethodChannel.Result) {
        val w = width
        val h = height
        val pixels = ByteBuffer.allocateDirect(w * h * 4).order(ByteOrder.nativeOrder())
        GLES20.glReadPixels(0, 0, w, h, GLES20.GL_RGBA, GLES20.GL_UNSIGNED_BYTE, pixels)
        Thread {
            val bytes = try {
                val raw = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                raw.copyPixelsFromBuffer(pixels)
                // GL rows start at the bottom.
                val flip = android.graphics.Matrix().apply { postScale(1f, -1f) }
                val upright = Bitmap.createBitmap(raw, 0, 0, w, h, flip, false)
                val stream = ByteArrayOutputStream()
                upright.compress(Bitmap.CompressFormat.JPEG, 90, stream)
                stream.toByteArray()
            } catch (e: Exception) {
                Log.w(TAG, "snapshot failed", e)
                null
            } catch (e: OutOfMemoryError) {
                Log.w(TAG, "snapshot failed", e)
                null
            }
            main.post { result.success(bytes) }
        }.start()
    }

    override fun onActivityResumed(a: Activity) {
        if (a === activity) resume()
    }

    override fun onActivityPaused(a: Activity) {
        if (a === activity) pause()
    }

    override fun onActivityCreated(a: Activity, state: Bundle?) {}

    override fun onActivityStarted(a: Activity) {}

    override fun onActivityStopped(a: Activity) {}

    override fun onActivitySaveInstanceState(a: Activity, state: Bundle) {}

    override fun onActivityDestroyed(a: Activity) {}
}

/** Draws the camera image across the whole surface. */
private class CameraBackground {
    var texture = 0
        private set

    private var program = 0
    private var position = 0
    private var coordinate = 0

    private fun buffer(): FloatBuffer =
        ByteBuffer.allocateDirect(8 * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()

    private val corners = buffer().apply {
        put(floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f))
        position(0)
    }
    private val textureCorners = buffer()

    fun create() {
        val names = IntArray(1)
        GLES20.glGenTextures(1, names, 0)
        texture = names[0]
        val target = GLES11Ext.GL_TEXTURE_EXTERNAL_OES
        GLES20.glBindTexture(target, texture)
        GLES20.glTexParameteri(target, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(target, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)
        GLES20.glTexParameteri(target, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
        GLES20.glTexParameteri(target, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
        program = GLES20.glCreateProgram()
        GLES20.glAttachShader(
            program,
            shader(
                GLES20.GL_VERTEX_SHADER,
                """
                attribute vec4 a_position;
                attribute vec2 a_coordinate;
                varying vec2 v_coordinate;
                void main() {
                    gl_Position = a_position;
                    v_coordinate = a_coordinate;
                }
                """,
            ),
        )
        GLES20.glAttachShader(
            program,
            shader(
                GLES20.GL_FRAGMENT_SHADER,
                """
                #extension GL_OES_EGL_image_external : require
                precision mediump float;
                uniform samplerExternalOES u_texture;
                varying vec2 v_coordinate;
                void main() {
                    gl_FragColor = texture2D(u_texture, v_coordinate);
                }
                """,
            ),
        )
        GLES20.glLinkProgram(program)
        position = GLES20.glGetAttribLocation(program, "a_position")
        coordinate = GLES20.glGetAttribLocation(program, "a_coordinate")
    }

    private fun shader(type: Int, source: String): Int {
        val id = GLES20.glCreateShader(type)
        GLES20.glShaderSource(id, source.trimIndent())
        GLES20.glCompileShader(id)
        return id
    }

    fun draw(frame: Frame, geometryChanged: Boolean) {
        if (geometryChanged || frame.hasDisplayGeometryChanged()) {
            corners.position(0)
            textureCorners.position(0)
            frame.transformCoordinates2d(
                Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES,
                corners,
                Coordinates2d.TEXTURE_NORMALIZED,
                textureCorners,
            )
        }
        if (frame.timestamp == 0L) return
        corners.position(0)
        textureCorners.position(0)
        GLES20.glUseProgram(program)
        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture)
        GLES20.glVertexAttribPointer(position, 2, GLES20.GL_FLOAT, false, 0, corners)
        GLES20.glVertexAttribPointer(coordinate, 2, GLES20.GL_FLOAT, false, 0, textureCorners)
        GLES20.glEnableVertexAttribArray(position)
        GLES20.glEnableVertexAttribArray(coordinate)
        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
        GLES20.glDisableVertexAttribArray(position)
        GLES20.glDisableVertexAttribArray(coordinate)
    }
}
