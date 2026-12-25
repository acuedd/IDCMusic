package gt.com.acuedd.idcmusic

import androidx.core.content.FileProvider

/** Subclase propia para no chocar en el merge del manifest con otros FileProvider. */
class SheetFileProvider : FileProvider()
