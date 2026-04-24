import UIKit
import Photos
import CoreImage

class ViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    
    private let imageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.backgroundColor = .systemBackground
        imageView.isUserInteractionEnabled = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        return imageView
    }()
    
    private let selectButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("选择图片", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .medium)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let removeWatermarkButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("去水印", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .medium)
        button.isEnabled = false
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let saveButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle("保存图片", for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .medium)
        button.isEnabled = false
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    private let stackView: UIStackView = {
        let stackView = UIStackView()
        stackView.axis = .horizontal
        stackView.distribution = .fillEqually
        stackView.spacing = 16
        stackView.translatesAutoresizingMaskIntoConstraints = false
        return stackView
    }()
    
    private var originalImage: UIImage?
    private var processedImage: UIImage?
    private var selectionRect: CGRect = .zero
    private var selectionView: UIView?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupActions()
    }
    
    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "图片去水印"
        
        view.addSubview(imageView)
        view.addSubview(stackView)
        
        stackView.addArrangedSubview(selectButton)
        stackView.addArrangedSubview(removeWatermarkButton)
        stackView.addArrangedSubview(saveButton)
        
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            imageView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.6),
            
            stackView.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 30),
            stackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            stackView.heightAnchor.constraint(equalToConstant: 50)
        ])
        
        setupSelectionView()
    }
    
    private func setupSelectionView() {
        selectionView = UIView()
        selectionView?.backgroundColor = UIColor.red.withAlphaComponent(0.3)
        selectionView?.isHidden = true
        selectionView?.layer.borderColor = UIColor.red.cgColor
        selectionView?.layer.borderWidth = 2.0
        imageView.addSubview(selectionView!)
        
        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePanGesture(_:)))
        imageView.addGestureRecognizer(panGesture)
    }
    
    private func setupActions() {
        selectButton.addTarget(self, action: #selector(selectImage), for: .touchUpInside)
        removeWatermarkButton.addTarget(self, action: #selector(removeWatermark), for: .touchUpInside)
        saveButton.addTarget(self, action: #selector(saveImage), for: .touchUpInside)
    }
    
    @objc private func selectImage() {
        checkPhotoLibraryPermission { [weak self] granted in
            guard granted else {
                self?.showAlert(message: "需要相册权限才能选择图片")
                return
            }
            
            DispatchQueue.main.async {
                let imagePicker = UIImagePickerController()
                imagePicker.delegate = self
                imagePicker.sourceType = .photoLibrary
                imagePicker.allowsEditing = false
                self?.present(imagePicker, animated: true)
            }
        }
    }
    
    private func checkPhotoLibraryPermission(completion: @escaping (Bool) -> Void) {
        let status = PHPhotoLibrary.authorizationStatus()
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization { status in
                completion(status == .authorized)
            }
        default:
            completion(false)
        }
    }
    
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
        picker.dismiss(animated: true)
        
        if let image = info[.originalImage] as? UIImage {
            originalImage = image
            processedImage = image
            imageView.image = image
            removeWatermarkButton.isEnabled = true
            selectionView?.isHidden = false
            selectionRect = .zero
            selectionView?.frame = .zero
        }
    }
    
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }
    
    @objc private func handlePanGesture(_ gesture: UIPanGestureRecognizer) {
        let location = gesture.location(in: imageView)
        
        switch gesture.state {
        case .began:
            selectionRect.origin = location
            selectionRect.size = .zero
        case .changed:
            selectionRect.size = CGSize(width: location.x - selectionRect.origin.x,
                                         height: location.y - selectionRect.origin.y)
            selectionView?.frame = selectionRect.standardized
        case .ended:
            selectionRect = selectionRect.standardized
        default:
            break
        }
    }
    
    @objc private func removeWatermark() {
        guard let image = originalImage else {
            showAlert(message: "请先选择图片")
            return
        }
        
        if selectionRect == .zero {
            showAlert(message: "请先在图片上滑动选择水印区域")
            return
        }
        
        let imageSize = image.size
        let imageViewSize = imageView.bounds.size
        
        let scaleX = imageSize.width / imageViewSize.width
        let scaleY = imageSize.height / imageViewSize.height
        let scale = max(scaleX, scaleY)
        
        let offsetX = (imageViewSize.width - imageSize.width / scale) / 2
        let offsetY = (imageViewSize.height - imageSize.height / scale) / 2
        
        let adjustedRect = CGRect(
            x: (selectionRect.origin.x - offsetX) * scale,
            y: (selectionRect.origin.y - offsetY) * scale,
            width: selectionRect.width * scale,
            height: selectionRect.height * scale
        )
        
        if let processedImage = inpaintImage(image, in: adjustedRect) {
            self.processedImage = processedImage
            imageView.image = processedImage
            saveButton.isEnabled = true
            showAlert(message: "去水印完成！")
        } else {
            showAlert(message: "去水印失败，请重试")
        }
    }
    
    private func inpaintImage(_ image: UIImage, in rect: CGRect) -> UIImage? {
        guard let ciImage = CIImage(image: image) else { return nil }
        
        let maskImage = createMaskImage(size: image.size, rect: rect)
        guard let ciMask = CIImage(image: maskImage) else { return nil }
        
        let filter = CIFilter(name: "CIMaskedVariableBlur")
        filter?.setValue(ciImage, forKey: kCIInputImageKey)
        filter?.setValue(ciMask, forKey: "inputMask")
        filter?.setValue(20.0, forKey: kCIInputRadiusKey)
        
        guard let outputImage = filter?.outputImage else { return nil }
        
        let context = CIContext()
        guard let cgImage = context.createCGImage(outputImage, from: outputImage.extent) else { return nil }
        
        return UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
    }
    
    private func createMaskImage(size: CGSize, rect: CGRect) -> UIImage {
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        
        let context = UIGraphicsGetCurrentContext()
        context?.setFillColor(UIColor.black.cgColor)
        context?.fill(CGRect(origin: .zero, size: size))
        
        context?.setFillColor(UIColor.white.cgColor)
        context?.fill(rect)
        
        return UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
    }
    
    @objc private func saveImage() {
        guard let image = processedImage else {
            showAlert(message: "没有可保存的图片")
            return
        }
        
        checkPhotoLibraryPermission { [weak self] granted in
            guard granted else {
                self?.showAlert(message: "需要相册权限才能保存图片")
                return
            }
            
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, error in
                DispatchQueue.main.async {
                    if success {
                        self?.showAlert(message: "图片保存成功！")
                    } else {
                        self?.showAlert(message: "图片保存失败：\(error?.localizedDescription ?? "未知错误")")
                    }
                }
            }
        }
    }
    
    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default))
        present(alert, animated: true)
    }
}
