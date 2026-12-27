package com.siftix.siftix

/** Conservative peak-memory estimate for BitmapFactory image compression. */
object SqueezeMemoryPolicy {

    fun estimatedPeakBytes(
        width: Int,
        height: Int,
        sampleSize: Int,
        maxDimension: Int
    ): Long {
        if (width <= 0 || height <= 0 || sampleSize <= 0) return Long.MAX_VALUE

        val decodedWidth = ceilDiv(width, sampleSize)
        val decodedHeight = ceilDiv(height, sampleSize)
        val decodedBytes = byteCount(decodedWidth, decodedHeight)
        if (decodedBytes == Long.MAX_VALUE) return Long.MAX_VALUE

        if (maxDimension <= 0 || maxOf(decodedWidth, decodedHeight) <= maxDimension) {
            return decodedBytes
        }

        val ratio = maxDimension.toDouble() / maxOf(decodedWidth, decodedHeight)
        val outputWidth = (decodedWidth * ratio).toLong().coerceAtLeast(1L)
        val outputHeight = (decodedHeight * ratio).toLong().coerceAtLeast(1L)
        val outputBytes = byteCount(outputWidth, outputHeight)
        return if (outputBytes == Long.MAX_VALUE || Long.MAX_VALUE - decodedBytes < outputBytes) {
            Long.MAX_VALUE
        } else {
            decodedBytes + outputBytes
        }
    }

    fun fitsAvailableHeap(
        width: Int,
        height: Int,
        sampleSize: Int,
        maxDimension: Int,
        availableHeapBytes: Long,
        heapFraction: Double = 0.35
    ): Boolean {
        if (availableHeapBytes <= 0L || heapFraction <= 0.0 || heapFraction > 1.0) return false
        val budget = (availableHeapBytes.toDouble() * heapFraction).toLong()
        return estimatedPeakBytes(width, height, sampleSize, maxDimension) <= budget
    }

    private fun ceilDiv(value: Int, divisor: Int): Long =
        (value.toLong() + divisor.toLong() - 1L) / divisor.toLong()

    private fun byteCount(width: Long, height: Long): Long {
        if (width <= 0L || height <= 0L || width > Long.MAX_VALUE / height) return Long.MAX_VALUE
        val pixels = width * height
        return if (pixels > Long.MAX_VALUE / 4L) Long.MAX_VALUE else pixels * 4L
    }
}
